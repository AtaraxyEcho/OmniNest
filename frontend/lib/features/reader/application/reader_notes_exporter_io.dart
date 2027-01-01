import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:omninest/core/utils/file_saver.dart';

/// 清洗跨平台非法文件名字符（Windows 禁止 `<>:"/\|?*` 及控制字符，且禁止尾部点号/空格）。
String sanitizeExportFileName(String raw) {
  final cleaned = raw
      .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceAll(RegExp(r'[.\s]+$'), '');
  return cleaned.isEmpty ? 'reader-notes.txt' : cleaned;
}

/// 保存笔记字节：桌面走系统保存对话框，移动端写临时目录后交给系统分享。
Future<String?> saveReaderNotesBytes({
  required String suggestedName,
  required Uint8List bytes,
}) async {
  final safeName = sanitizeExportFileName(suggestedName);
  if (!localFileSaveUsesDialog) {
    final target = await resolveLocalSavePath(suggestedName: safeName);
    if (target == null) {
      return null;
    }
    await File(target).writeAsBytes(bytes, flush: true);
    final result = await deliverLocalFile(path: target, fileName: safeName);
    return switch (result) {
      LocalFileSaveSaved(:final path) => path,
      LocalFileSaveShared() => safeName,
      LocalFileSaveCancelled() => null,
    };
  }
  final ext =
      safeName.contains('.') ? safeName.split('.').last.toLowerCase() : 'txt';
  final extensions =
      ext == 'md' ? const <String>['md', 'txt'] : const <String>['txt'];
  final location = await getSaveLocation(
    suggestedName: safeName,
    acceptedTypeGroups: <XTypeGroup>[
      XTypeGroup(label: 'Text', extensions: extensions),
    ],
  );
  if (location == null) {
    return null;
  }
  await File(location.path).writeAsBytes(bytes, flush: true);
  return location.path;
}
