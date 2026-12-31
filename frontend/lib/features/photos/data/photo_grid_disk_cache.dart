import 'dart:typed_data';

import 'package:omninest/features/photos/data/photo_grid_disk_cache_stub.dart'
    if (dart.library.io) 'package:omninest/features/photos/data/photo_grid_disk_cache_io.dart';

/// 照片墙轻量微缩图扁平磁盘缓存单例（零 SQLite）。
class PhotoGridDiskCache {
  PhotoGridDiskCache._();

  static final PhotoGridDiskCache instance = PhotoGridDiskCache._();
  final PlatformPhotoGridDiskCache _platform = PlatformPhotoGridDiskCache();

  Future<Uint8List?> read(String key) => _platform.read(key);

  Future<void> write(String key, Uint8List bytes) =>
      _platform.write(key, bytes);

  Future<void> clear() => _platform.clear();
}
