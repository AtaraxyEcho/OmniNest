import 'package:omninest/core/network/api_url_resolver.dart';

const Set<String> _photoUrlKeys = <String>{
  'coverUrl',
  'sourceUrl',
  'motionVideoUrl',
  'downloadUrl',
  'url',
  'thumbUrl',
  'avatarUrl',
  'previewUrl',
};

/// 递归解析照片接口 JSON 中后端下发的根相对资源路径（如 `/api/v1/public/file-content/...`），
/// 避免桌面端缺少主机名或子路径部署丢失前缀导致 404。
Map<String, dynamic> resolvePhotoPayloadUrls(
  String apiBaseUrl,
  Map<String, dynamic> raw,
) {
  final resolved = <String, dynamic>{};
  raw.forEach((key, value) {
    if (_photoUrlKeys.contains(key) && value is String && value.isNotEmpty) {
      resolved[key] = resolveServerApiUrl(apiBaseUrl, value);
    } else if (value is Map<String, dynamic>) {
      resolved[key] = resolvePhotoPayloadUrls(apiBaseUrl, value);
    } else if (value is Map) {
      resolved[key] = resolvePhotoPayloadUrls(
        apiBaseUrl,
        Map<String, dynamic>.from(value),
      );
    } else if (value is List) {
      resolved[key] = _resolveList(apiBaseUrl, value);
    } else {
      resolved[key] = value;
    }
  });
  return resolved;
}

List<dynamic> _resolveList(String apiBaseUrl, List<dynamic> items) {
  return items
      .map((entry) {
        if (entry is Map<String, dynamic>) {
          return resolvePhotoPayloadUrls(apiBaseUrl, entry);
        }
        if (entry is Map) {
          return resolvePhotoPayloadUrls(
            apiBaseUrl,
            Map<String, dynamic>.from(entry),
          );
        }
        if (entry is List) {
          return _resolveList(apiBaseUrl, entry);
        }
        return entry;
      })
      .toList(growable: false);
}
