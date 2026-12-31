import 'dart:typed_data';

/// Web 平台扁平磁盘缓存空实现：由浏览器原生 HTTP 缓存与响应 `immutable` 接管。
class PlatformPhotoGridDiskCache {
  Future<Uint8List?> read(String key) async => null;

  Future<void> write(String key, Uint8List bytes) async {}

  Future<void> clear() async {}
}
