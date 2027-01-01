/// Reader Phase A 组织域模型：显式阅读状态（纯 3 态）、自定义书单、服务端分面与批量操作。
class ReaderReadingStatus {
  const ReaderReadingStatus._();

  static const String unread = 'UNREAD';
  static const String reading = 'READING';
  static const String completed = 'COMPLETED';

  static const List<String> values = <String>[unread, reading, completed];

  static String normalize(String? raw, {double? progressPercent}) {
    final upper = raw?.trim().toUpperCase();
    if (upper == unread || upper == reading || upper == completed) {
      return upper!;
    }
    if (progressPercent == null || progressPercent <= 0) {
      return unread;
    }
    final ratio =
        progressPercent > 1.0 ? progressPercent / 100.0 : progressPercent;
    return ratio >= 0.90 ? completed : reading;
  }
}

/// 服务端白名单排序字段。
enum ReaderServerSortBy {
  recentRead('recent_read'),
  updatedAt('updated_at'),
  createdAt('created_at'),
  title('title'),
  author('author'),
  releaseDate('release_date'),
  rating('rating'),
  progress('progress'),
  collectionOrder('collection_order');

  const ReaderServerSortBy(this.apiValue);

  final String apiValue;
}

/// 批量操作动作类型。
enum ReaderBatchAction {
  addToBookshelf('ADD_TO_BOOKSHELF'),
  removeFromBookshelf('REMOVE_FROM_BOOKSHELF'),
  setStatus('SET_STATUS'),
  addToCollection('ADD_TO_COLLECTION'),
  removeFromCollection('REMOVE_FROM_COLLECTION'),
  queueScrape('QUEUE_SCRAPE'),
  delete('DELETE');

  const ReaderBatchAction(this.apiValue);

  final String apiValue;
}

/// 用户自定义书单模型。
class ReaderCollection {
  const ReaderCollection({
    required this.id,
    required this.name,
    this.description,
    this.icon,
    this.accentColor,
    this.sortOrder = 0,
    this.pinned = false,
    this.itemCount = 0,
    this.previewCoverUrls = const <String>[],
    this.createdAt,
    this.updatedAt,
  });

  factory ReaderCollection.fromJson(Map<String, dynamic> json) {
    final rawCovers = json['previewCoverUrls'];
    return ReaderCollection(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: _nonEmpty(json['description']),
      icon: _nonEmpty(json['icon']),
      accentColor: _nonEmpty(json['accentColor']),
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
      pinned: json['pinned'] == true,
      itemCount: (json['itemCount'] as num?)?.toInt() ?? 0,
      previewCoverUrls:
          rawCovers is List
              ? rawCovers
                  .map((e) => e?.toString().trim() ?? '')
                  .where((e) => e.isNotEmpty)
                  .toList(growable: false)
              : const <String>[],
      createdAt: _parseTime(json['createdAt']),
      updatedAt: _parseTime(json['updatedAt']),
    );
  }

  final String id;
  final String name;
  final String? description;
  final String? icon;
  final String? accentColor;
  final int sortOrder;
  final bool pinned;
  final int itemCount;
  final List<String> previewCoverUrls;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}

/// 分面标签计数。
class ReaderFacetCount {
  const ReaderFacetCount({required this.label, required this.count});

  factory ReaderFacetCount.fromJson(Map<String, dynamic> json) {
    return ReaderFacetCount(
      label: json['label']?.toString() ?? '',
      count: (json['count'] as num?)?.toInt() ?? 0,
    );
  }

  final String label;
  final int count;
}

/// 书库/书架服务端分面统计。
class ReaderFacets {
  const ReaderFacets({
    this.allCount = 0,
    this.unreadCount = 0,
    this.readingCount = 0,
    this.completedCount = 0,
    this.genres = const <ReaderFacetCount>[],
  });

  factory ReaderFacets.fromJson(Map<String, dynamic> json) {
    final rawGenres = json['genres'];
    return ReaderFacets(
      allCount: (json['allCount'] as num?)?.toInt() ?? 0,
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
      readingCount: (json['readingCount'] as num?)?.toInt() ?? 0,
      completedCount: (json['completedCount'] as num?)?.toInt() ?? 0,
      genres:
          rawGenres is List
              ? rawGenres
                  .whereType<Map>()
                  .map(
                    (m) =>
                        ReaderFacetCount.fromJson(Map<String, dynamic>.from(m)),
                  )
                  .where((g) => g.label.isNotEmpty)
                  .toList(growable: false)
              : const <ReaderFacetCount>[],
    );
  }

  final int allCount;
  final int unreadCount;
  final int readingCount;
  final int completedCount;
  final List<ReaderFacetCount> genres;
}

/// 批量操作单项失败明细。
class ReaderBatchFailedItem {
  const ReaderBatchFailedItem({required this.itemId, required this.reason});

  factory ReaderBatchFailedItem.fromJson(Map<String, dynamic> json) {
    return ReaderBatchFailedItem(
      itemId: json['itemId']?.toString() ?? '',
      reason: json['reason']?.toString() ?? '',
    );
  }

  final String itemId;
  final String reason;
}

/// 批量操作执行结果。
class ReaderBatchResult {
  const ReaderBatchResult({
    required this.action,
    required this.succeededIds,
    required this.failedItems,
  });

  factory ReaderBatchResult.fromJson(Map<String, dynamic> json) {
    final rawSuccess = json['succeededIds'];
    final rawFailed = json['failedItems'];
    return ReaderBatchResult(
      action: json['action']?.toString() ?? '',
      succeededIds:
          rawSuccess is List
              ? rawSuccess.map((e) => e.toString()).toList(growable: false)
              : const <String>[],
      failedItems:
          rawFailed is List
              ? rawFailed
                  .whereType<Map>()
                  .map(
                    (m) => ReaderBatchFailedItem.fromJson(
                      Map<String, dynamic>.from(m),
                    ),
                  )
                  .toList(growable: false)
              : const <ReaderBatchFailedItem>[],
    );
  }

  final String action;
  final List<String> succeededIds;
  final List<ReaderBatchFailedItem> failedItems;

  bool get hasFailures => failedItems.isNotEmpty;
}

String? _nonEmpty(dynamic value) {
  final text = value?.toString().trim();
  return (text == null || text.isEmpty) ? null : text;
}

DateTime? _parseTime(dynamic value) {
  if (value == null || value.toString().isEmpty) return null;
  return DateTime.tryParse(value.toString().replaceFirst(' ', 'T'))?.toLocal();
}
