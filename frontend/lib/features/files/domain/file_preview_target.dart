import 'package:omninest/features/files/domain/file_node.dart';

/// 统一文件预览目标：同时覆盖受管网盘节点与外部云盘直览文件。
sealed class FilePreviewTarget {
  const FilePreviewTarget();

  String get name;
  int get sizeBytes;
  String? get mimeType;
}

/// 受管网盘（MinIO / 本地挂载）文件节点预览目标。
class ManagedFilePreviewTarget extends FilePreviewTarget {
  const ManagedFilePreviewTarget(this.file);

  final FileNode file;

  @override
  String get name => file.name;

  @override
  int get sizeBytes => file.sizeBytes;

  @override
  String? get mimeType => file.mimeType;
}

/// 外部存储账户内文件直览目标（零入库污染、零主存储复制）。
class ExternalFilePreviewTarget extends FilePreviewTarget {
  const ExternalFilePreviewTarget({
    required this.accountId,
    required this.path,
    required this.name,
    required this.sizeBytes,
    this.mimeType,
  });

  final String accountId;
  final String path;
  @override
  final String name;
  @override
  final int sizeBytes;
  @override
  final String? mimeType;

  @override
  bool operator ==(Object other) =>
      other is ExternalFilePreviewTarget &&
      other.accountId == accountId &&
      other.path == path;

  @override
  int get hashCode => Object.hash(accountId, path);
}

/// 后端签发的外部文件直览与直下票据。
class ExternalContentTicket {
  const ExternalContentTicket({
    required this.contentUrl,
    required this.downloadUrl,
    required this.fileName,
    required this.sizeBytes,
    required this.mimeType,
    required this.storageSourceKind,
    this.playbackSessionId,
    this.expiresAt,
  });

  final String? playbackSessionId;
  final String contentUrl;
  final String downloadUrl;
  final String fileName;
  final int sizeBytes;
  final String mimeType;
  final DateTime? expiresAt;
  final String storageSourceKind;
}
