/// OPDS 应用令牌信息（不含明文）。
class ReaderOpdsToken {
  const ReaderOpdsToken({
    required this.id,
    required this.label,
    required this.tokenPrefix,
    this.lastUsedAt,
    this.expiresAt,
    this.createdAt,
  });

  factory ReaderOpdsToken.fromJson(Map<String, dynamic> json) {
    return ReaderOpdsToken(
      id: json['id']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      tokenPrefix: json['tokenPrefix']?.toString() ?? '',
      lastUsedAt: _parseTime(json['lastUsedAt']),
      expiresAt: _parseTime(json['expiresAt']),
      createdAt: _parseTime(json['createdAt']),
    );
  }

  final String id;
  final String label;
  final String tokenPrefix;
  final DateTime? lastUsedAt;
  final DateTime? expiresAt;
  final DateTime? createdAt;
}

/// 当前用户的 OPDS 状态与令牌总览。
class ReaderOpdsOverview {
  const ReaderOpdsOverview({
    this.enabled = false,
    this.pageSize = 50,
    this.opdsV12Path = '/api/v1/reader/opds/v1.2',
    this.opdsV20Path = '/api/v1/reader/opds/v2',
    this.tokens = const <ReaderOpdsToken>[],
  });

  factory ReaderOpdsOverview.fromJson(Map<String, dynamic> json) {
    final rawTokens = json['tokens'];
    return ReaderOpdsOverview(
      enabled: json['enabled'] == true,
      pageSize: (json['pageSize'] as num?)?.toInt() ?? 50,
      opdsV12Path:
          json['opdsV12Path']?.toString() ?? '/api/v1/reader/opds/v1.2',
      opdsV20Path: json['opdsV20Path']?.toString() ?? '/api/v1/reader/opds/v2',
      tokens:
          rawTokens is List
              ? rawTokens
                  .whereType<Map>()
                  .map(
                    (e) =>
                        ReaderOpdsToken.fromJson(Map<String, dynamic>.from(e)),
                  )
                  .toList(growable: false)
              : const <ReaderOpdsToken>[],
    );
  }

  final bool enabled;
  final int pageSize;
  final String opdsV12Path;
  final String opdsV20Path;
  final List<ReaderOpdsToken> tokens;
}

/// 新建 OPDS 令牌响应（含一次性明文）。
class ReaderCreatedOpdsToken {
  const ReaderCreatedOpdsToken({required this.token, required this.rawToken});

  factory ReaderCreatedOpdsToken.fromJson(Map<String, dynamic> json) {
    return ReaderCreatedOpdsToken(
      token: ReaderOpdsToken.fromJson(
        Map<String, dynamic>.from(json['token'] as Map? ?? const {}),
      ),
      rawToken: json['rawToken']?.toString() ?? '',
    );
  }

  final ReaderOpdsToken token;
  final String rawToken;
}

/// 疑似重复组中的单册候选条目。
class ReaderDuplicateCandidate {
  const ReaderDuplicateCandidate({
    required this.itemId,
    required this.title,
    this.authorName,
    required this.itemType,
    required this.contentKind,
    required this.spaceType,
    required this.fileSizeBytes,
    required this.progressPercent,
    required this.readingStatus,
    required this.annotationCount,
    required this.bookmarkCount,
    this.updatedAt,
  });

  factory ReaderDuplicateCandidate.fromJson(Map<String, dynamic> json) {
    return ReaderDuplicateCandidate(
      itemId: json['itemId']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      authorName: _nonEmpty(json['authorName']),
      itemType: json['itemType']?.toString() ?? '',
      contentKind: json['contentKind']?.toString() ?? 'TEXT',
      spaceType: json['spaceType']?.toString() ?? 'PERSONAL',
      fileSizeBytes: (json['fileSizeBytes'] as num?)?.toInt() ?? 0,
      progressPercent: (json['progressPercent'] as num?)?.toDouble() ?? 0.0,
      readingStatus: json['readingStatus']?.toString() ?? 'UNREAD',
      annotationCount: (json['annotationCount'] as num?)?.toInt() ?? 0,
      bookmarkCount: (json['bookmarkCount'] as num?)?.toInt() ?? 0,
      updatedAt: _parseTime(json['updatedAt']),
    );
  }

  final String itemId;
  final String title;
  final String? authorName;
  final String itemType;
  final String contentKind;
  final String spaceType;
  final int fileSizeBytes;
  final double progressPercent;
  final String readingStatus;
  final int annotationCount;
  final int bookmarkCount;
  final DateTime? updatedAt;
}

/// 语义查重命中分组（按 ISBN 或 归一化标题+作者）。
class ReaderDuplicateGroup {
  const ReaderDuplicateGroup({
    required this.groupKey,
    required this.matchReason,
    required this.displayLabel,
    required this.items,
  });

  factory ReaderDuplicateGroup.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return ReaderDuplicateGroup(
      groupKey: json['groupKey']?.toString() ?? '',
      matchReason: json['matchReason']?.toString() ?? 'TITLE_AUTHOR',
      displayLabel: json['displayLabel']?.toString() ?? '',
      items:
          rawItems is List
              ? rawItems
                  .whereType<Map>()
                  .map(
                    (e) => ReaderDuplicateCandidate.fromJson(
                      Map<String, dynamic>.from(e),
                    ),
                  )
                  .toList(growable: false)
              : const <ReaderDuplicateCandidate>[],
    );
  }

  final String groupKey;
  final String matchReason;
  final String displayLabel;
  final List<ReaderDuplicateCandidate> items;
}

/// 重复书合并结果。
class ReaderDuplicateMergeResult {
  const ReaderDuplicateMergeResult({
    required this.keepItemId,
    required this.removedItemIds,
    required this.migratedAnnotations,
    required this.migratedBookmarks,
    required this.migratedCollections,
  });

  factory ReaderDuplicateMergeResult.fromJson(Map<String, dynamic> json) {
    final rawRemoved = json['removedItemIds'];
    return ReaderDuplicateMergeResult(
      keepItemId: json['keepItemId']?.toString() ?? '',
      removedItemIds:
          rawRemoved is List
              ? rawRemoved.map((e) => e.toString()).toList(growable: false)
              : const <String>[],
      migratedAnnotations: (json['migratedAnnotations'] as num?)?.toInt() ?? 0,
      migratedBookmarks: (json['migratedBookmarks'] as num?)?.toInt() ?? 0,
      migratedCollections: (json['migratedCollections'] as num?)?.toInt() ?? 0,
    );
  }

  final String keepItemId;
  final List<String> removedItemIds;
  final int migratedAnnotations;
  final int migratedBookmarks;
  final int migratedCollections;
}

String? _nonEmpty(dynamic value) {
  final text = value?.toString().trim();
  return (text == null || text.isEmpty) ? null : text;
}

DateTime? _parseTime(dynamic value) {
  if (value == null || value.toString().isEmpty) return null;
  return DateTime.tryParse(value.toString().replaceFirst(' ', 'T'))?.toLocal();
}
