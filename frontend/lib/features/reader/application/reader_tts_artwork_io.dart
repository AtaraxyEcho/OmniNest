import 'dart:async' show unawaited;
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:omninest/features/reader/reader_debug_log.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

final Map<String, Uri> _stagedCoverUris = <String, Uri>{};
const int _stagedCoverLimit = 32;
const String _artDirName = 'omninest_reader_tts_art';

/// 将阅读器已鉴权拉取的封面字节落盘到临时目录并返回 `file://` URI。
///
/// Android `audio_service` 通过 `BitmapFactory.decodeFile(uri.path)` 读取通知栏封面，
/// 无法直接访问需要认证的站内 API 路径，因此需要先落盘为本地只读缓存文件。
Future<Uri?> stageReaderTtsCoverFileUri({
  required String itemId,
  required Future<Uint8List?> Function() loadCoverBytes,
}) async {
  final trimmedId = itemId.trim();
  if (trimmedId.isEmpty) {
    return null;
  }
  final cached = _stagedCoverUris[trimmedId];
  if (cached != null) {
    try {
      if (await File.fromUri(cached).exists()) {
        return cached;
      }
    } on Object {
      _stagedCoverUris.remove(trimmedId);
    }
  }
  try {
    final bytes = await loadCoverBytes();
    if (bytes == null || bytes.isEmpty) {
      return null;
    }
    final tempDir = await getTemporaryDirectory();
    final artDir = Directory(p.join(tempDir.path, _artDirName));
    if (!await artDir.exists()) {
      await artDir.create(recursive: true);
    }
    final safeId = trimmedId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final file = File(p.join(artDir.path, '$safeId.img'));
    await file.writeAsBytes(bytes, flush: true);
    final uri = Uri.file(file.path);
    if (_stagedCoverUris.length >= _stagedCoverLimit) {
      final oldestKey = _stagedCoverUris.keys.first;
      final oldestUri = _stagedCoverUris.remove(oldestKey);
      if (oldestUri != null) {
        unawaited(_deleteFileQuietly(oldestUri));
      }
    }
    _stagedCoverUris[trimmedId] = uri;
    return uri;
  } on Object catch (error) {
    if (kDebugMode) {
      readerDebugLog('TTS: stage cover artwork failed: ${error.runtimeType}');
    }
    return null;
  }
}

/// 登出或切换账号时清空内存映射并删除临时落盘的明文封面，防止跨账号隐私泄漏。
Future<void> clearStagedReaderTtsCoverFiles() async {
  _stagedCoverUris.clear();
  try {
    final tempDir = await getTemporaryDirectory();
    final artDir = Directory(p.join(tempDir.path, _artDirName));
    if (await artDir.exists()) {
      await artDir.delete(recursive: true);
    }
  } on Object catch (error) {
    if (kDebugMode) {
      readerDebugLog('TTS: clear staged cover files failed: $error');
    }
  }
}

Future<void> _deleteFileQuietly(Uri uri) async {
  try {
    final file = File.fromUri(uri);
    if (await file.exists()) {
      await file.delete();
    }
  } on Object {
    // 忽略瞬时文件占用错误
  }
}
