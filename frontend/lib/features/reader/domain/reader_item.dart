import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/domain/reader_status_constants.dart';

class ReaderItemDetail {
  const ReaderItemDetail({
    required this.item,
    this.progress,
    this.chapters = const [],
  });

  factory ReaderItemDetail.fromJson(Map<String, dynamic> json) {
    return ReaderItemDetail(
      item: ReaderItem.fromJson(_asMap(json['item'])),
      progress:
          json['progress'] is Map
              ? ReaderProgress.fromJson(
                Map<String, dynamic>.from(json['progress'] as Map),
              )
              : null,
      chapters:
          json['chapters'] is List
              ? _parseChapters(json['chapters'] as List)
              : const [],
    );
  }

  final ReaderItem item;
  final ReaderProgress? progress;

  /// 章节列表（由客户端 EPUB 解析提供，后端不存储）
  final List<ReaderChapter> chapters;

  static List<ReaderChapter> _parseChapters(List<dynamic> list) {
    return list.whereType<Map>().map((item) {
      final map = Map<String, dynamic>.from(item);
      return ReaderChapter(
        id: map['id']?.toString() ?? '',
        title: map['title']?.toString() ?? '',
        chapterNumber: _asDouble(map['chapterNumber']),
        pageCount: _nullableInt(map['pageCount']),
        contentPath: map['contentPath']?.toString(),
      );
    }).toList();
  }
}

class ReaderItem {
  const ReaderItem({
    required this.id,
    required this.title,
    required this.itemType,
    required this.updatedAt,
    this.createdAt,
    this.fileNodeId,
    this.authorName,
    this.coverUrl,
    this.description,
    this.publisher,
    this.language,
    this.rating,
    this.progressPercent,
    this.addedToBookshelf = false,
    this.spaceType = 'PERSONAL',
    this.currentChapterTitle,
    this.metadataStatus,
    this.metadataSource,
    this.releaseDate,
    this.genres,
    this.serialStatus,
    this.isbn,
    this.contentKind = 'TEXT',
    this.importStatus,
    this.parseErrorCode,
    this.parseErrorMessage,
    this.readerType = 'BOOK',
    this.seriesName,
    this.volumeNumber,
    this.coverImageUrl,
    this.hasManualMetadataOverride = false,
    this.manifestVersion = 0,
    this.readingStatus,
    this.statusManual = false,
    this.completedAt,
    this.lastReadAt,
    this.collectionIds = const <String>[],
  });

  factory ReaderItem.fromJson(Map<String, dynamic> json) {
    return ReaderItem(
      id: json['id']?.toString() ?? '',
      fileNodeId: json['fileNodeId']?.toString(),
      itemType: json['itemType']?.toString() ?? 'EPUB',
      title: json['title']?.toString() ?? 'Untitled',
      authorName: json['authorName']?.toString(),
      coverUrl: json['coverUrl']?.toString(),
      description: json['description']?.toString(),
      publisher: json['publisher']?.toString(),
      language: json['language']?.toString(),
      rating: _nullableDouble(json['rating']),
      progressPercent: _nullableDouble(json['progressPercent']),
      createdAt: _parseDateTime(json['createdAt']),
      updatedAt: _parseDateTime(json['updatedAt']),
      addedToBookshelf: _asBool(json['addedToBookshelf']),
      spaceType: json['spaceType']?.toString() ?? 'PERSONAL',
      currentChapterTitle: json['currentChapterTitle']?.toString(),
      metadataStatus: json['metadataStatus']?.toString(),
      metadataSource: json['metadataSource']?.toString(),
      releaseDate: _parseDateTime(json['releaseDate']),
      genres: _parseStringList(json['genres']),
      serialStatus: json['serialStatus']?.toString(),
      isbn: json['isbn']?.toString(),
      contentKind: json['contentKind']?.toString() ?? 'TEXT',
      importStatus: json['importStatus']?.toString(),
      parseErrorCode: json['parseErrorCode']?.toString(),
      parseErrorMessage: json['parseErrorMessage']?.toString(),
      readerType:
          json['readerType']?.toString() ??
          (json['contentKind']?.toString().toUpperCase() == 'COMIC'
              ? 'COMIC'
              : 'BOOK'),
      seriesName: json['seriesName']?.toString(),
      volumeNumber: _nullableInt(json['volumeNumber']),
      coverImageUrl: json['coverImageUrl']?.toString(),
      hasManualMetadataOverride: _asBool(json['hasManualMetadataOverride']),
      manifestVersion: (json['manifestVersion'] as num?)?.toInt() ?? 0,
      readingStatus: json['readingStatus']?.toString(),
      statusManual: _asBool(json['statusManual']),
      completedAt: _parseDateTime(json['completedAt']),
      lastReadAt: _parseDateTime(json['lastReadAt']),
      collectionIds:
          _parseStringList(json['collectionIds']) ?? const <String>[],
    );
  }

  final String id;
  final DateTime? createdAt;
  final String? fileNodeId;
  final String itemType;
  final String title;
  final String? authorName;
  final String? coverUrl;
  final String? description;
  final String? publisher;
  final String? language;
  final double? rating;
  final double? progressPercent;
  final DateTime? updatedAt;

  /// 是否已加入书架
  final bool addedToBookshelf;

  /// 文件所属空间类型（PERSONAL / SHARED）
  final String spaceType;

  /// 当前阅读章节标题（仪表盘继续阅读时显示）
  final String? currentChapterTitle;

  /// 元数据刮削状态（PENDING / LOCAL_ONLY / FAILED / MANUAL / MATCHED）
  final String? metadataStatus;

  /// 元数据来源标识（如 LOCAL_EPUB / BANGUMI / GOOGLE_BOOKS / OPEN_LIBRARY / CUSTOM / MANUAL）
  final String? metadataSource;

  /// 出版日期
  final DateTime? releaseDate;

  /// 分类标签列表
  final List<String>? genres;

  /// 连载状态（ONGOING / COMPLETED / UNKNOWN）
  final String? serialStatus;

  /// ISBN，来自 reader_items.external_ids 的 isbn 键
  final String? isbn;

  /// 内容类型（TEXT / COMIC）
  final String contentKind;

  /// 导入状态（READY / PARSING / PARTIAL_FAILED / FAILED）
  final String? importStatus;

  /// 最近一次解析错误码
  final String? parseErrorCode;

  /// 最近一次解析错误信息
  final String? parseErrorMessage;

  /// 桌面书库的手动展示类型（BOOK / COMIC / MANGA），不改变源文件解析类型。
  final String readerType;

  /// 系列与卷号为跨设备同步的手动元数据。
  final String? seriesName;
  final int? volumeNumber;

  /// 用户提供的外部封面地址；为空时使用导入封面。
  final String? coverImageUrl;

  /// 首次编辑时服务端保存了原始元数据快照，可执行 Restore original。
  final bool hasManualMetadataOverride;

  /// 服务端清单版本号：章节偏移与目录的唯一版本标识，每次重解析递增。
  /// 本地元数据与章节切片缓存用它判失效，避免改标题等元数据操作误清缓存。
  final int manifestVersion;

  /// 用户级阅读状态（UNREAD / READING / COMPLETED）；缺失时按进度比例推导。
  final String? readingStatus;

  /// 是否为用户手动锁定状态（防止回翻已读完书籍时被自动降回在读）。
  final bool statusManual;

  /// 当前用户最近完读时刻。
  final DateTime? completedAt;

  /// 当前用户最近阅读时刻。
  final DateTime? lastReadAt;

  /// 当前用户将该条目归入的自定义书单 ID 列表。
  final List<String> collectionIds;

  /// 对外一致的有效阅读状态（纯 3 态）。
  String get effectiveReadingStatus => ReaderReadingStatus.normalize(
    readingStatus,
    progressPercent: progressPercent,
  );

  bool get isCompleted =>
      effectiveReadingStatus == ReaderReadingStatus.completed;
  bool get isReading => effectiveReadingStatus == ReaderReadingStatus.reading;
  bool get isUnread => effectiveReadingStatus == ReaderReadingStatus.unread;

  /// 是否有封面图
  bool get hasCover => coverUrl != null && coverUrl!.isNotEmpty;

  /// 是否为漫画类型
  bool get isComic => contentKind == 'COMIC';

  bool get isDisplayedAsComic => readerType == 'COMIC' || readerType == 'MANGA';

  /// 是否正在解析
  bool get isParsing => importStatus == ReaderImportStatus.parsing;

  /// 是否部分失败（部分来源导入失败）
  bool get isPartialFailed => importStatus == ReaderImportStatus.partialFailed;

  /// 是否完全失败
  bool get isFailed => importStatus == ReaderImportStatus.failed;
}

int _asInt(dynamic value) => switch (value) {
  int() => value,
  num() => value.toInt(),
  _ => int.tryParse(value?.toString() ?? '') ?? 0,
};

double _asDouble(dynamic value) => switch (value) {
  double() => value,
  num() => value.toDouble(),
  _ => double.tryParse(value?.toString() ?? '') ?? 0.0,
};

int? _nullableInt(dynamic value) {
  if (value == null || value.toString().isEmpty) return null;
  return _asInt(value);
}

double? _nullableDouble(dynamic value) {
  if (value == null || value.toString().isEmpty) return null;
  return _asDouble(value);
}

bool _asBool(dynamic value) {
  if (value is bool) return value;
  return value?.toString().toLowerCase() == 'true';
}

DateTime? _parseDateTime(dynamic value) {
  if (value == null || value.toString().isEmpty) return null;
  return DateTime.tryParse(value.toString().replaceFirst(' ', 'T'))?.toLocal();
}

Map<String, dynamic> _asMap(dynamic value) {
  if (value is! Map) return const {};
  return Map<String, dynamic>.from(value);
}

List<String>? _parseStringList(dynamic value) {
  if (value is! List) return null;
  final result = value.whereType<String>().toList();
  return result.isEmpty ? null : result;
}

/// 阅读条目列表分页：书架/书库/管理页滚动加载消费。
class ReaderItemPage {
  const ReaderItemPage({
    required this.items,
    required this.page,
    required this.size,
    required this.totalElements,
    required this.totalPages,
  });

  factory ReaderItemPage.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return ReaderItemPage(
      items:
          rawItems is List
              ? rawItems
                  .whereType<Map<String, dynamic>>()
                  .map(ReaderItem.fromJson)
                  .toList(growable: false)
              : const <ReaderItem>[],
      page: (json['page'] as num?)?.toInt() ?? 0,
      size: (json['size'] as num?)?.toInt() ?? 50,
      totalElements: (json['totalElements'] as num?)?.toInt() ?? 0,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 0,
    );
  }

  final List<ReaderItem> items;
  final int page;
  final int size;
  final int totalElements;
  final int totalPages;

  bool get hasMore => page + 1 < totalPages;
}
