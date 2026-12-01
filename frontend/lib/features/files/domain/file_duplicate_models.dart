/// 按服务端 SHA-256 聚合的重复文件分组与移入回收站结果模型。
class FileDuplicateItem {
  const FileDuplicateItem({
    required this.id,
    this.parentId,
    required this.name,
    required this.path,
    this.mimeType,
    required this.sizeBytes,
    this.createdAt,
    this.updatedAt,
    required this.recommendedKeep,
  });

  final String id;
  final String? parentId;
  final String name;
  final String path;
  final String? mimeType;
  final int sizeBytes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// 每组最早创建的一份为 true，界面默认保留不勾选。
  final bool recommendedKeep;
}

class FileDuplicateGroup {
  const FileDuplicateGroup({
    required this.sha256,
    required this.fileCount,
    required this.singleFileBytes,
    required this.reclaimableBytes,
    required this.items,
  });

  final String sha256;
  final int fileCount;
  final int singleFileBytes;
  final int reclaimableBytes;
  final List<FileDuplicateItem> items;
}

class FileDuplicateGroupPage {
  const FileDuplicateGroupPage({
    required this.items,
    required this.page,
    required this.size,
    required this.totalElements,
    required this.totalPages,
  });

  final List<FileDuplicateGroup> items;
  final int page;
  final int size;
  final int totalElements;
  final int totalPages;

  bool get hasMore => page + 1 < totalPages;
}

class FileDuplicateTrashItemResult {
  const FileDuplicateTrashItemResult({
    required this.id,
    required this.status,
    this.errorCode,
    this.message,
  });

  final String id;
  final String status;
  final String? errorCode;
  final String? message;

  bool get isSuccess => status == 'SUCCESS';
}
