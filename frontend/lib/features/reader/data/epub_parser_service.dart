import 'dart:async';
import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:gbk_codec/gbk_codec.dart';
import 'package:omninest/core/config/file_size_thresholds.dart';
import 'package:omninest/core/utils/lenient_uri_decode.dart';
import 'package:omninest/features/reader/data/epub_archive_loader.dart';
import 'package:omninest/features/reader/data/epub_archive_source.dart';
import 'package:omninest/features/reader/domain/reader_html_scan.dart';
import 'package:omninest/features/reader/reader_debug_log.dart';
import 'package:xml/xml.dart';

/// EPUB 内部文本声明了客户端无法解码的字符集。
///
/// 客户端只带 GBK 与 UTF-8/UTF-16 的解码能力：Big5/cp936 之类没有码表（Dart 标准库不提供，
/// 引表包与 AGENTS 的依赖收敛原则冲突）。这类条目过去会落进 `allowMalformed` 静默产出乱码，
/// 读者看到"打开成功但内容是坏的"，比明确失败更难诊断。
class EpubUnsupportedEncodingException implements Exception {
  const EpubUnsupportedEncodingException(this.encoding);

  /// XHTML/OPF 里声明的原始编码名。
  final String encoding;

  @override
  String toString() => 'EpubUnsupportedEncodingException: $encoding';
}

/// 按条目声明解码 EPUB 内部文本。
///
/// 中文圈常见旧制 EPUB 的内部 XHTML/OPF 为 GBK 编码；严格 utf8 解码会
/// 抛异常导致章节静默空白。顺序是：BOM/字节形状判 UTF-16 → 声明名判 GBK 家族 →
/// 其余声明先试严格 UTF-8（纯 ASCII 但声明写错的条目仍能读），只有两者都不成立才
/// 显式报"编码不支持"。
String decodeEpubText(List<int> bytes) {
  final byteOrder = _utf16ByteOrder(bytes);
  if (byteOrder != null) {
    return _decodeUtf16(bytes, bigEndian: byteOrder == _Utf16Order.bigEndian);
  }
  final declared = _declaredEncoding(bytes);
  if (declared != null) {
    final normalized =
        declared.replaceAll('-', '').replaceAll('_', '').toLowerCase();
    if (_isGbkFamily(normalized)) {
      // `gbk` 的映射表以双字节 GBK 码元为键，逐字节查表永不命中（等价 Latin-1）；
      // 必须使用按双字节组合查表的 `gbk_bytes`。
      return gbk_bytes.decode(bytes);
    }
    if (normalized == 'utf16le') {
      return _decodeUtf16(bytes, bigEndian: false);
    }
    if (normalized == 'utf16be') {
      return _decodeUtf16(bytes, bigEndian: true);
    }
    if (!_isUtf8Family(normalized)) {
      try {
        return utf8.decode(bytes);
      } on FormatException {
        throw EpubUnsupportedEncodingException(declared);
      }
    }
  }
  return utf8.decode(bytes, allowMalformed: true);
}

bool _isUtf8Family(String normalized) =>
    normalized == 'utf8' ||
    normalized == 'utf' ||
    normalized == 'unicode11utf8' ||
    normalized.isEmpty;

enum _Utf16Order { littleEndian, bigEndian }

/// 识别 UTF-16：BOM 优先，其次用"ASCII 文本每隔一字节为 0"的字节形状。
///
/// 没有 BOM 且没声明可辨的 UTF-16 名时，声明正则也会被 NUL 打断，所以字节形状这一路
/// 是不能省的第二道判据。
_Utf16Order? _utf16ByteOrder(List<int> bytes) {
  if (bytes.length >= 2) {
    if (bytes[0] == 0xFF && bytes[1] == 0xFE) {
      return _Utf16Order.littleEndian;
    }
    if (bytes[0] == 0xFE && bytes[1] == 0xFF) {
      return _Utf16Order.bigEndian;
    }
  }
  // XML 文本必以 `<`（0x3C）开头；UTF-16 编码下它落在偶字节，另一个字节是 0。
  if (bytes.length >= 8) {
    final littleEndianShaped = bytes[0] == 0x3C && bytes[1] == 0x00;
    final bigEndianShaped = bytes[0] == 0x00 && bytes[1] == 0x3C;
    if (!littleEndianShaped && !bigEndianShaped) {
      return null;
    }
    final nulOnEvenBytes = bigEndianShaped;
    for (var i = 2; i < 8; i++) {
      final shouldBeZero = nulOnEvenBytes ? i.isEven : i.isOdd;
      if (shouldBeZero != (bytes[i] == 0x00)) {
        return null;
      }
    }
    return littleEndianShaped
        ? _Utf16Order.littleEndian
        : _Utf16Order.bigEndian;
  }
  return null;
}

String _decodeUtf16(List<int> bytes, {required bool bigEndian}) {
  var start = 0;
  if (bytes.length >= 2 &&
      ((bytes[0] == 0xFF && bytes[1] == 0xFE) ||
          (bytes[0] == 0xFE && bytes[1] == 0xFF))) {
    start = 2;
  }
  final buffer = StringBuffer();
  for (var i = start; i + 1 < bytes.length; i += 2) {
    var unit =
        bigEndian
            ? (bytes[i] << 8) | bytes[i + 1]
            : (bytes[i + 1] << 8) | bytes[i];
    if (unit >= 0xD800 && unit <= 0xDBFF && i + 3 < bytes.length) {
      final next =
          bigEndian
              ? (bytes[i + 2] << 8) | bytes[i + 3]
              : (bytes[i + 3] << 8) | bytes[i + 2];
      if (next >= 0xDC00 && next <= 0xDFFF) {
        buffer.writeCharCode(
          0x10000 + ((unit - 0xD800) << 10) + (next - 0xDC00),
        );
        i += 2;
        continue;
      }
    }
    buffer.writeCharCode(unit);
  }
  return buffer.toString();
}

String? _declaredEncoding(List<int> bytes) {
  final head = utf8.decode(bytes.take(200).toList(), allowMalformed: true);
  final match = RegExp(
    r'''encoding\s*=\s*["']([^"']+)["']''',
    caseSensitive: false,
  ).firstMatch(head);
  return match?.group(1)?.trim();
}

bool _isGbkFamily(String name) {
  final normalized = name.replaceAll('-', '').toLowerCase();
  return normalized == 'gbk' ||
      normalized == 'gb2312' ||
      normalized == 'gb18030';
}

/// EPUB 归档超过安全解析边界。
class EpubParseLimitException implements Exception {
  const EpubParseLimitException(this.message);

  final String message;

  @override
  String toString() => 'EpubParseLimitException: $message';
}

/// 一章的解析产物。
///
/// 样式表不再拼进正文随章节流动：[stylesheetPool] 是这本书声明的全部样式表
/// （归档内路径 → 文本，按 manifest 顺序），[stylesheetRefs] 是**本章 head 里
/// `<link>` 的生效次序**。两者分开存才修掉逐章重复携带：一本 393 章的书把 12KB
/// 的 CSS 插进每一章，就是 4.8MB 进缓存，而真正跟着章变的只有那串路径。
typedef EpubChapterPayload =
    ({
      String xhtml,
      List<String> stylesheetRefs,
      Map<String, String> stylesheetPool,
    });

/// 按本章次序从书级样式表池拼出解析侧要的样式表全文。
///
/// 引用了池里不存在的路径（清单截断、或样式表文件缺失）就跳过，与采集侧同一口径：
/// 缺一两张表只是降级到阅读器默认档，不能因此把整章的次序挪位。
/// 每份表前留一个换行，避免上一份的最后一条规则与下一份的选择器粘连。
String buildChapterStylesheetCss(Map<String, String> pool, List<String> refs) {
  final buffer = StringBuffer();
  for (final ref in refs) {
    final text = pool[ref];
    if (text == null) continue;
    buffer
      ..write('\n')
      ..write(text);
  }
  return buffer.toString();
}

/// EPUB 文件解析服务
///
/// 从 EPUB ZIP 归档中提取元数据、封面和章节内容。
/// 使用 archive + xml 包，不依赖 epubx（避免 image 版本冲突）。
class EpubParserService {
  static const _maxArchiveEntries = 10000;
  static const _maxExpandedBytes = FileSizeThresholds.epubMaxExpandedBytes;
  static const _maxExpansionRatio = 250;
  static const _ratioCheckThresholdBytes =
      FileSizeThresholds.epubRatioCheckThresholdBytes;
  static const _maxTextEntryBytes = FileSizeThresholds.epubMaxTextEntryBytes;

  /// 样式表读取上限：文件数与总字符数。超出的部分按截断处理，
  /// 一本用十几份 css 或写了巨型样式表的书不能拖慢每章加载。
  static const _maxStylesheetFiles = 16;
  static const _maxStylesheetCharacters = 256 * 1024;

  /// 缓存已解压的 Archive，避免重复解压整个 ZIP 归档。
  Archive? _cachedArchive;
  List<_StylesheetPart>? _cachedStylesheetParts;
  int? _cachedArchiveHash;
  int? _cachedArchiveLength;
  String? _cachedArchivePath;
  EpubArchiveSource? _fileSource;

  /// 当前归档实例已保留的解压字节数，超过阈值即释放整个归档。
  int _retainedEntryBytes = 0;

  /// 当前归档实例**真实解压**出来的累计字节数。
  ///
  /// `_validateArchive` 的整包预算只能按目录里声明的 uncompressedSize 求和，那是书
  /// 自己写的数：谎报小值就能绕过预检。逐条读取时拿到的是解压后的真实长度，
  /// 累计到同一个上限才是可信的容量闸门。
  int _inflatedEntryBytes = 0;

  /// 当前持有租约的数量。归档被持有时不得释放或重开。
  int _leaseHolders = 0;

  /// 等待中的租约请求（FIFO）。
  final List<void Function()> _leaseWaiters = [];

  /// 持有期间收到释放请求时记下来，等最后一个租约归还后再执行。
  bool _releaseRequested = false;

  /// 获取缓存的 Archive，未命中时在原生端放入后台 isolate 解压并缓存，避免阻塞 UI 线程。
  Future<Archive?> _getCachedArchive(Uint8List archiveBytes) async {
    final hash = _computeHash(archiveBytes);
    if (_cachedArchive != null &&
        _cachedArchiveLength == archiveBytes.length &&
        _cachedArchiveHash == hash) {
      return _cachedArchive;
    }
    // 调用方已持有互斥租约：此处直接清理旧归档即可，不得调用 releaseArchive()，
    // 否则在 _leaseHolders > 0 时会置位 _releaseRequested=true，导致本章节租约归还后
    // 立刻销毁刚刚缓存的新归档，使每章切页都退化为全包重解。
    _doReleaseArchive();
    final archive =
        kIsWeb
            ? ZipDecoder().decodeBytes(archiveBytes)
            : await compute(_decodeEpubArchiveBytes, archiveBytes);
    _validateArchive(archive, archiveBytes.length);
    _cachedArchive = archive;
    _cachedArchiveHash = hash;
    _cachedArchiveLength = archiveBytes.length;
    return _cachedArchive;
  }

  /// 获取文件流归档缓存，未命中时打开并缓存。
  ///
  /// 调用方必须持有租约：换路径意味着关闭上一个 `InputFileStream`，
  /// 而它可能正被另一个章节的预处理读取。
  Archive? _getCachedFileArchive(String path) {
    if (_cachedArchive != null && _cachedArchivePath == path) {
      return _cachedArchive;
    }
    // 租约互斥保证同一时刻无并发读取者，直接关闭旧文件源而不触发延迟自毁标志。
    _doReleaseArchive();
    final source = openEpubArchiveFile(path);
    try {
      _validateArchive(source.archive, source.compressedBytes);
      _fileSource = source;
      _cachedArchive = source.archive;
      _cachedArchivePath = path;
      return _cachedArchive;
    } catch (_) {
      source.close();
      rethrow;
    }
  }

  /// 取得一次归档使用租约。
  ///
  /// 归档内部是同一个文件句柄上的 `FileBuffer`，两个章节并发读取会互相打乱读取位置；
  /// 而"解析＋图片预处理"整段跨多次 await，只有在整段期间持有租约，
  /// 邻章预取才不能中途关闭当前章正在使用的流。
  /// 租约互斥：同一时刻只有一个持有者，预取因此排在当前章之后。
  Future<EpubArchiveLease> acquireLease() {
    if (_leaseHolders == 0) {
      _leaseHolders = 1;
      return Future<EpubArchiveLease>.value(EpubArchiveLease(this));
    }
    final completer = Completer<EpubArchiveLease>();
    _leaseWaiters.add(() {
      _leaseHolders += 1;
      completer.complete(EpubArchiveLease(this));
    });
    return completer.future;
  }

  void _releaseLease() {
    if (_leaseHolders == 0) {
      return;
    }
    _leaseHolders -= 1;
    if (_leaseWaiters.isNotEmpty) {
      _leaseWaiters.removeAt(0)();
      return;
    }
    if (_releaseRequested) {
      _releaseRequested = false;
      _doReleaseArchive();
    }
  }

  /// 释放正在使用的 Archive：调用方必须已归还全部租约，
  /// 否则本次释放被推迟到最后一个租约归还时执行。
  void releaseArchive() {
    if (_leaseHolders > 0 || _leaseWaiters.isNotEmpty) {
      _releaseRequested = true;
      return;
    }
    _doReleaseArchive();
  }

  void _doReleaseArchive() {
    _fileSource?.close();
    _fileSource = null;
    _cachedArchive = null;
    _cachedArchiveHash = null;
    _cachedArchiveLength = null;
    _cachedArchivePath = null;
    _cachedStylesheetParts = null;
    _retainedEntryBytes = 0;
    _inflatedEntryBytes = 0;
  }

  /// 获取当前缓存的 Archive（仅供持有租约期间读取）。
  Archive? get cachedArchive => _cachedArchive;

  /// 计算字节数组的快速哈希（采样 + 长度）。
  int _computeHash(Uint8List bytes) {
    // 采样首尾各 100 字节 + 长度，平衡速度和碰撞率
    var hash = bytes.length;
    final sampleSize = bytes.length < 200 ? bytes.length : 100;
    for (var i = 0; i < sampleSize; i++) {
      hash = hash * 31 + bytes[i];
    }
    for (var i = bytes.length - sampleSize; i < bytes.length; i++) {
      hash = hash * 31 + bytes[i];
    }
    return hash;
  }

  /// 解析 EPUB 元数据和章节目录

  /// 从原生文件流解析 EPUB 元数据和章节目录。

  /// 判断 EPUB 是否为固定版式（漫画/图片型 EPUB）。
  ///
  /// 检查 OPF 中的 `rendition:layout` 属性。
  /// 返回 `true` 表示 pre-paginated（固定版式），应按漫画方式解析。

  /// 从原生文件流判断 EPUB 是否为固定版式。

  /// 按需解析单个章节的 XHTML 内容。
  ///
  /// 调用方必须持有 [acquireLease] 取得的租约，直到本章的图片预处理完成：
  /// 本方法只在归档上读取，不再自行释放归档——旧实现在入口 `releaseArchive()`
  /// 会让邻章预取关掉当前章仍在使用的文件流，并把解压缓存彻底作废。
  Future<EpubChapterPayload?> parseChapter(
    Uint8List archiveBytes,
    String contentPath,
  ) {
    assert(_leaseHolders > 0, 'parseChapter 必须在持有归档租约时调用');
    return _parseChapterArchive(
      () => _getCachedArchive(archiveBytes),
      contentPath,
    );
  }

  /// 从原生文件流按需解析单个章节。同样要求调用方持有租约。
  Future<EpubChapterPayload?> parseChapterFile(
    String path,
    String contentPath,
  ) {
    assert(_leaseHolders > 0, 'parseChapterFile 必须在持有归档租约时调用');
    return _parseChapterArchive(
      () async => _getCachedFileArchive(path),
      contentPath,
    );
  }

  Future<EpubChapterPayload?> _parseChapterArchive(
    Future<Archive?> Function() loadArchive,
    String contentPath,
  ) async {
    try {
      final archive = await loadArchive();
      if (archive == null) return null;

      final containerEntry = _findEntry(archive, 'META-INF/container.xml');
      if (containerEntry == null) return null;
      final opfPath = _parseContainerXml(_entryBytes(containerEntry));
      if (opfPath == null) return null;

      final directPath = _normalizeArchivePath(
        lenientDecodeComponent(contentPath),
      );
      final fullPath = _resolvePath(opfPath, contentPath);
      final fileEntry =
          _findExactEntry(archive, fullPath) ??
          _findExactEntry(archive, directPath) ??
          _findEntry(archive, fullPath);
      if (fileEntry == null) {
        if (kDebugMode) {
          readerDebugLog('EPUB: chapter file not found: $fullPath');
        }
        return null;
      }

      final xhtml = decodeEpubText(_entryBytes(fileEntry));
      final parts = _bookStylesheetParts(archive, opfPath);
      return (
        xhtml: xhtml,
        stylesheetRefs: _chapterStylesheetRefs(
          parts: parts,
          opfPath: opfPath,
          contentPath: contentPath,
          xhtml: xhtml,
        ),
        stylesheetPool: {for (final part in parts) part.path: part.text},
      );
    } on EpubParseLimitException {
      rethrow;
    } on EpubUnsupportedEncodingException {
      // 编码不支持必须冒到提示层：吞成 null 会让读者看到"章节不存在"而不是"这章编码读不了"。
      rethrow;
    } catch (e) {
      if (kDebugMode) {
        readerDebugLog('EPUB: parseChapter failed for $contentPath: $e');
      }
      return null;
    }
  }

  /// 读这本书声明的样式表，按 OPF manifest 顺序收集（media-type 为 text/css 的条目）。
  ///
  /// 任何失败都只返回已经读到的部分：没有样式表的书照常渲染，读坏的样式表降级到
  /// 阅读器默认档，一章正文不能因为样式表而失败。按归档身份缓存，同一本书的
  /// 全部章节共用一份。
  List<_StylesheetPart> _bookStylesheetParts(Archive archive, String opfPath) {
    final cached = _cachedStylesheetParts;
    if (cached != null) return cached;
    final parts = <_StylesheetPart>[];
    try {
      final opfEntry =
          _findExactEntry(archive, _normalizeArchivePath(opfPath)) ??
          _findEntry(archive, opfPath);
      if (opfEntry != null) {
        final document = XmlDocument.parse(
          decodeEpubText(_entryBytes(opfEntry)),
        );
        final hrefs = <String>[];
        for (final item in document.findAllElements('item')) {
          final mediaType = item.getAttribute('media-type')?.toLowerCase();
          final href = item.getAttribute('href');
          if (mediaType != 'text/css' || href == null || href.isEmpty) {
            continue;
          }
          hrefs.add(href);
          if (hrefs.length >= _maxStylesheetFiles) break;
        }
        var totalCharacters = 0;
        for (final href in hrefs) {
          final path = _resolvePath(opfPath, href);
          final entry =
              _findExactEntry(archive, path) ?? _findEntry(archive, path);
          if (entry == null) continue;
          final text = decodeEpubText(_entryBytes(entry));
          parts.add(_StylesheetPart(path, text));
          totalCharacters += text.length;
          if (totalCharacters >= _maxStylesheetCharacters) break;
        }
      }
    } on Exception catch (error) {
      if (kDebugMode) {
        readerDebugLog('EPUB: stylesheet read failed: $error');
      }
    }
    _cachedStylesheetParts = parts;
    return parts;
  }

  /// 这一章生效的样式表次序，取**本章 head 里 `<link>` 的书写顺序**。
  ///
  /// EPUB 的层叠次序由章节自己的 link 决定，不是 manifest 的条目顺序：西遊記的
  /// manifest 是 pgepub→0→1，而每章 head 是 0→1→pgepub，完全倒置，同特异度冲突
  /// 规则的胜负会反（SE 那四本恰好两边一致，所以从未显形）。因此这份次序必须按章
  /// 存下来，不能拿 manifest 序给整本书拼一份了事。本章一个 link 都没有时退回
  /// manifest 顺序——读不到样式表只是降级，不能把书自己的排版意图丢掉。
  ///
  /// 返回的是 [parts] 里真实存在的路径（link 指向清单外的文件按不存在处理），拼文本
  /// 交给 [buildChapterStylesheetCss]：次序与全文两处各写一份就会漂。
  List<String> _chapterStylesheetRefs({
    required List<_StylesheetPart> parts,
    required String opfPath,
    required String contentPath,
    required String xhtml,
  }) {
    if (parts.isEmpty) return const [];
    final chapterPath = _resolvePath(opfPath, contentPath);
    final byPath = {for (final part in parts) part.path: part};
    final ordered = <String>[];
    for (final href in _chapterStylesheetHrefs(xhtml, chapterPath)) {
      if (byPath.containsKey(href) && !ordered.contains(href)) {
        ordered.add(href);
      }
    }
    if (ordered.isEmpty) {
      return [for (final part in parts) part.path];
    }
    // link 没提到的声明文件仍在书里生效（例如只被别的章节引用的公共表），
    // 按 manifest 顺序补在后面，保持相对次序不变。
    for (final part in parts) {
      if (!ordered.contains(part.path)) ordered.add(part.path);
    }
    return ordered;
  }

  /// 章节 head 中 `<link rel="stylesheet">` 指向的归档内路径，按书写顺序。
  ///
  /// 只认 href，属性顺序不限；相对路径按本章所在目录解析，与 `_resolvePath` 同源。
  List<String> _chapterStylesheetHrefs(String xhtml, String chapterPath) {
    final directory =
        chapterPath.contains('/')
            ? chapterPath.substring(0, chapterPath.lastIndexOf('/'))
            : '';
    final hrefs = <String>[];
    for (final tag in scanHtmlTags(xhtml, const {'link'})) {
      // rel 是空格分隔的多值属性：`" stylesheet "` 与 `alternate stylesheet` 都是
      // 合法写法，整串比较会把前者判成"不是样式表"。EPUB2 的 `alternate` 是给
      // 读者换用的样式，默认不参与渲染，跟着解析会盖掉正文样式。
      final relTokens =
          tag
              .attributeValue('rel')
              ?.toLowerCase()
              .split(RegExp(r'\s+'))
              .where((token) => token.isNotEmpty)
              .toSet() ??
          const <String>{};
      if (!relTokens.contains('stylesheet') ||
          relTokens.contains('alternate')) {
        continue;
      }
      final href = tag.attributeValue('href');
      if (href == null || href.isEmpty) continue;
      // 样式表的 link 写坏不能拖垮整章正文：越界路径在归一化时会抛，跳过这一条。
      try {
        hrefs.add(_normalizeArchivePath('$directory/$href'));
      } on FormatException {
        continue;
      }
      if (hrefs.length >= _maxStylesheetFiles) break;
    }
    return hrefs;
  }

  // ── Private helpers ──────────────────────────────────────────

  /// 在归档中查找文件（忽略大小写和前导斜杠）
  ArchiveFile? _findEntry(Archive archive, String path) {
    // 直接匹配
    var entry = archive.findFile(path);
    if (entry != null) return entry;

    // 去掉前导斜杠
    if (path.startsWith('/')) {
      entry = archive.findFile(path.substring(1));
      if (entry != null) return entry;
    }

    // 尝试小写路径
    entry = archive.findFile(path.toLowerCase());
    if (entry != null) return entry;

    // 段边界锚定的兜底匹配：书里常见"条目少了容器前缀"或"路径多了一层根目录"，
    // 所以两端各允许一次整段相等。不锚定段边界的 endsWith 会让任意尾部相同的条目
    // 抢走路径 —— 清单写 `OEBPS/text/chapter1.xhtml` 而归档里先出现一个
    // `pter1.xhtml` 时，旧写法读到的是那个杂项文件，读者看到张冠李戴的一章。
    final wanted = path.replaceAll('\\', '/').toLowerCase();
    for (final file in archive.files) {
      final name = file.name.replaceAll('\\', '/').toLowerCase();
      if (name.isEmpty || wanted.isEmpty) continue;
      if (name == wanted ||
          name.endsWith('/$wanted') ||
          wanted.endsWith('/$name')) {
        return file;
      }
    }
    return null;
  }

  ArchiveFile? _findExactEntry(Archive archive, String path) {
    final normalizedPath = _normalizeArchivePath(path).toLowerCase();
    for (final file in archive.files) {
      if (_normalizeArchivePath(file.name).toLowerCase() == normalizedPath) {
        return file;
      }
    }
    return _findExactEntryByRecoveredName(archive, normalizedPath);
  }

  /// 旧中文工具打包的 ZIP 条目名常用 GBK 字节，而 archive 4.x 对非 UTF-8 条目名
  /// 逐字节回退成 Latin-1（字节保留、字形错乱），与已按 GBK 正确解码的 OPF href
  /// 对不上，章节因此静默变 null。把乱码名还原成字节再按 GBK 重解一次参与比较。
  ArchiveFile? _findExactEntryByRecoveredName(
    Archive archive,
    String normalizedPath,
  ) {
    for (final file in archive.files) {
      final recovered = _recoverGbkName(file.name);
      if (recovered == null) {
        continue;
      }
      try {
        if (_normalizeArchivePath(recovered).toLowerCase() == normalizedPath) {
          return file;
        }
      } on FormatException {
        continue;
      }
    }
    return null;
  }

  /// 名字全在 Latin-1 范围内时才值得尝试重解（archive 的逐字节回退即此形态）。
  String? _recoverGbkName(String name) {
    var hasNonAscii = false;
    for (final unit in name.codeUnits) {
      if (unit > 0xFF) {
        return null;
      }
      if (unit > 0x7F) {
        hasNonAscii = true;
      }
    }
    if (!hasNonAscii) {
      return null;
    }
    try {
      final recovered = gbk_bytes.decode(latin1.encode(name));
      return recovered == name ? null : recovered;
    } on FormatException {
      return null;
    }
  }

  /// 校验归档目录和展开容量边界。
  void _validateArchive(Archive archive, int compressedBytes) {
    if (archive.files.length > _maxArchiveEntries) {
      throw const EpubParseLimitException('EPUB 归档条目数量超过 10000');
    }
    var expandedBytes = 0;
    for (final file in archive.files) {
      if (file.isSymbolicLink) {
        throw EpubParseLimitException('EPUB 不允许符号链接条目: ${file.name}');
      }
      final normalized = file.name.replaceAll('\\', '/');
      final segments = normalized.split('/');
      if (normalized.startsWith('/') || segments.contains('..')) {
        throw EpubParseLimitException('EPUB 条目路径不安全: ${file.name}');
      }
      if (file.size < 0 || expandedBytes > _maxExpandedBytes - file.size) {
        throw const EpubParseLimitException('EPUB 总展开体积超过 1 GiB');
      }
      expandedBytes += file.size;
    }
    if (expandedBytes > _ratioCheckThresholdBytes &&
        compressedBytes > 0 &&
        expandedBytes > compressedBytes * _maxExpansionRatio) {
      throw const EpubParseLimitException('EPUB 压缩比超过安全上限');
    }
  }

  /// 安全读取归档条目字节。
  ///
  /// 不 `clear()` 条目：archive 4.x 的 `ArchiveFile.clear()` 会把内容来源一并丢弃，
  /// 之后同一条目再读只得到 0 字节，而 `size` 仍报原值绕过大小校验（D-35）。
  /// 解压结果随归档实例保留，累计超过阈值时释放整个归档（有租约则延后到归还）。
  Uint8List _entryBytes(
    ArchiveFile entry, {
    int maxBytes = _maxTextEntryBytes,
  }) {
    if (entry.size < 0 || entry.size > maxBytes) {
      throw EpubParseLimitException('归档条目超过解析上限: ${entry.name}');
    }
    final content = entry.content;
    if (content.length > maxBytes) {
      throw EpubParseLimitException('归档条目解压后超过解析上限: ${entry.name}');
    }
    _inflatedEntryBytes += content.length;
    if (_inflatedEntryBytes > _maxExpandedBytes) {
      throw const EpubParseLimitException('EPUB 实际展开体积超过 1 GiB');
    }
    _retainedEntryBytes += content.length;
    if (_retainedEntryBytes > FileSizeThresholds.epubRetainedEntryBytes) {
      releaseArchive();
    }
    return content;
  }

  /// 受控读取归档条目的解压字节：归档图片这类"正文之外的大条目"也必须走这里。
  ///
  /// 直接取 `ArchiveFile.content` 会把解压字节永久留在归档实例里，且完全不计入
  /// 本服务的解压与保留量闸门——多图章节连续阅读时归档内存永不按阈值释放。
  Uint8List readArchiveEntryBytes(ArchiveFile entry, {required int maxBytes}) =>
      _entryBytes(entry, maxBytes: maxBytes);

  /// 解析 container.xml 获取 OPF 路径
  String? _parseContainerXml(Uint8List bytes) {
    try {
      final doc = XmlDocument.parse(decodeEpubText(bytes));
      final rootfile = doc.findAllElements('rootfile').firstOrNull;
      return rootfile?.getAttribute('full-path');
    } on EpubParseLimitException {
      rethrow;
    } on EpubUnsupportedEncodingException {
      rethrow;
    } catch (e) {
      if (kDebugMode) {
        readerDebugLog('EPUB: container.xml parse failed: $e');
      }
      return null;
    }
  }

  /// 从 OPF 中提取 Dublin Core 元素

  /// 从 OPF 中提取封面图片

  /// 构建 manifest 映射 (id → href)

  /// 从 OPF spine 构建章节 href 列表

  // ── TOC 层级解析 ──

  /// 解析 TOC 文件获取章节层级映射。
  ///
  /// 返回 Map<相对href, level>，level 从 0 开始。
  /// 优先解析 EPUB3 nav.xhtml，回退到 EPUB2 toc.ncx。

  /// 解析 EPUB3 nav.xhtml（<nav epub:type="toc">）

  /// 递归遍历 nav.xhtml 的 <ol> 结构

  /// 解析 EPUB2 toc.ncx（`<navMap>`/`<navPoint>`）

  /// 递归遍历 toc.ncx 的 `<navPoint>` 结构

  /// 根据 href 查找 TOC 中的层级，回退到 0
  ///
  /// tocLevels 的 key 已经是完整路径（相对于 EPUB 根目录），
  /// spine href 需要解析为完整路径后比较。

  /// 从 HTML 中提取标题（第一个 h1-h6）

  /// 解析相对路径
  String _resolvePath(String basePath, String relativePath) {
    final decoded = lenientDecodeComponent(relativePath);
    if (decoded.startsWith('/')) {
      return _normalizeArchivePath(decoded);
    }
    final normalizedBase = _normalizeArchivePath(basePath);
    final lastSlash = normalizedBase.lastIndexOf('/');
    final baseDirectory =
        lastSlash < 0 ? '' : normalizedBase.substring(0, lastSlash + 1);
    return _normalizeArchivePath('$baseDirectory$decoded');
  }

  String _normalizeArchivePath(String path) {
    final pathWithoutFragment = path
        .split('#')
        .first
        .split('?')
        .first
        .replaceAll('\\', '/');
    final resolved = <String>[];
    for (final part in pathWithoutFragment.split('/')) {
      if (part.isEmpty || part == '.') {
        continue;
      }
      if (part == '..') {
        if (resolved.isEmpty) {
          throw const FormatException('EPUB 归档路径越界');
        }
        resolved.removeLast();
        continue;
      }
      resolved.add(part);
    }
    return resolved.join('/');
  }

  /// 去除 HTML 标签，提取纯文本
}

/// 归档使用租约。归还前，归档不会被释放、重开或换路径。
///
/// 由 [EpubParserService.acquireLease] 取得，必须在 `finally` 中 [release]；
/// 重复归还是无害的。
class EpubArchiveLease {
  EpubArchiveLease(this._service);

  final EpubParserService _service;

  bool _released = false;

  /// 归还租约。
  void release() {
    if (_released) {
      return;
    }
    _released = true;
    _service._releaseLease();
  }
}

/// 一份已读出的样式表：归档内路径与文本。路径用来匹配章节的 `<link>`。
class _StylesheetPart {
  const _StylesheetPart(this.path, this.text);

  final String path;
  final String text;
}

/// 顶层 isolate 入口：在后台线程解码 EPUB ZIP 字节流，避免阻塞 UI isolate。
Archive _decodeEpubArchiveBytes(Uint8List bytes) {
  return ZipDecoder().decodeBytes(bytes);
}
