import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 在独立后台 Isolate 扫描并按修改时间淘汰超限缓存文件，避免阻塞 UI 线程事件循环。
void _trimDirectorySync(String rootPath, int maxFiles, int trimTargetFiles) {
  final root = Directory(rootPath);
  if (!root.existsSync()) {
    return;
  }
  final entries = <(File file, DateTime modified)>[];
  try {
    for (final entity in root.listSync(recursive: true, followLinks: false)) {
      if (entity is File && entity.path.endsWith('.bin')) {
        try {
          entries.add((entity, entity.statSync().modified));
        } on Object {
          // 忽略并发删除的文件。
        }
      }
    }
  } on Object {
    return;
  }
  if (entries.length <= maxFiles) {
    return;
  }
  entries.sort((a, b) => a.$2.compareTo(b.$2));
  final removeCount = entries.length - trimTargetFiles;
  for (var i = 0; i < removeCount; i++) {
    try {
      entries[i].$1.deleteSync();
    } on Object {
      // 忽略正被占用或已删除的缓存文件。
    }
  }
}

/// 零 SQLite 扁平文件磁盘缓存（对标 Ente Photos / Immich 桌面端照片墙缓存）。
///
/// 按 SHA-256 前两字符分 256 桶目录直接读写二进制缩略图，彻底绕开
/// `flutter_cache_manager` 每张卡片触发 `sqflite_ffi` 查库与更新 `touched` 的
/// 同步/异步锁竞争，并在写入超过上限时于后台 Isolate 淘汰最旧文件。
class PlatformPhotoGridDiskCache {
  static const String _dirName = 'omninest_photo_grid_v1';
  static const int _maxFiles = 2400;
  static const int _trimTargetFiles = 1800;

  Directory? _rootDir;
  Future<Directory?>? _initFuture;
  int _writesSinceTrim = 0;
  bool _trimming = false;

  Future<Directory?> _ensureRootDir() {
    final existing = _rootDir;
    if (existing != null) {
      return Future<Directory?>.value(existing);
    }
    return _initFuture ??= _initRootDir();
  }

  Future<Directory?> _initRootDir() async {
    try {
      final temp = await getTemporaryDirectory();
      final root = Directory(p.join(temp.path, _dirName));
      if (!await root.exists()) {
        await root.create(recursive: true);
      }
      _rootDir = root;
      return root;
    } on Object {
      // 单测环境无平台路径插件时优雅降级为纯内存缓存。
      return null;
    }
  }

  String _hashKey(String key) => sha256.convert(utf8.encode(key)).toString();

  File _fileFor(Directory root, String hash) {
    final bucket = hash.substring(0, 2);
    return File(p.join(root.path, bucket, '$hash.bin'));
  }

  Future<Uint8List?> read(String key) async {
    final root = await _ensureRootDir();
    if (root == null) {
      return null;
    }
    final hash = _hashKey(key);
    final file = _fileFor(root, hash);
    try {
      if (!await file.exists()) {
        return null;
      }
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        return null;
      }
      return bytes;
    } on Object {
      return null;
    }
  }

  Future<void> write(String key, Uint8List bytes) async {
    if (bytes.isEmpty) {
      return;
    }
    final root = await _ensureRootDir();
    if (root == null) {
      return;
    }
    final hash = _hashKey(key);
    final target = _fileFor(root, hash);
    try {
      final parent = target.parent;
      if (!await parent.exists()) {
        await parent.create(recursive: true);
      }
      final tmp = File(
        '${target.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
      );
      await tmp.writeAsBytes(bytes, flush: false);
      try {
        await tmp.rename(target.path);
      } on Object {
        // Windows 下目标文件被并发读取时直接覆盖写入并清理临时文件。
        await target.writeAsBytes(bytes, flush: false);
        if (await tmp.exists()) {
          await tmp.delete();
        }
      }
      _writesSinceTrim++;
      if (_writesSinceTrim >= 80 && !_trimming) {
        _writesSinceTrim = 0;
        unawaited(_trimIfNeeded(root));
      }
    } on Object {
      // 磁盘写入失败不影响内存展示。
    }
  }

  Future<void> _trimIfNeeded(Directory root) async {
    if (_trimming) return;
    _trimming = true;
    try {
      final rootPath = root.path;
      await Isolate.run(
        () => _trimDirectorySync(rootPath, _maxFiles, _trimTargetFiles),
      );
    } on Object {
      // 忽略后台清理异常。
    } finally {
      _trimming = false;
    }
  }

  Future<void> clear() async {
    final root = await _ensureRootDir();
    if (root == null) return;
    try {
      if (await root.exists()) {
        await root.delete(recursive: true);
        await root.create(recursive: true);
      }
    } on Object {
      // 忽略清理失败。
    }
  }
}
