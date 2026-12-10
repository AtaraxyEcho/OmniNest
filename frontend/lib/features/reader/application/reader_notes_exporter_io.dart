import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:omninest/core/utils/file_saver.dart';

/// 保存笔记字节：桌面走系统保存对话框，移动端写临时目录后交给系统分享。
Future<String?> saveReaderNotesBytes({
  required String suggestedName,
  required Uint8List bytes,
}) async {
  if (!localFileSaveUsesDialog) {
    final target = await resolveLocalSavePath(suggestedName: suggestedName);
    if (target == null) {
      return null;
    }
    await File(target).writeAsBytes(bytes, flush: true);
    final result = await deliverLocalFile(
      path: target,
      fileName: suggestedName,
    );
    return switch (result) {
      LocalFileSaveSaved(:final path) => path,
      LocalFileSaveShared() => suggestedName,
      LocalFileSaveCancelled() => null,
    };
  }
  final location = await getSaveLocation(
    suggestedName: suggestedName,
    acceptedTypeGroups: const <XTypeGroup>[
      XTypeGroup(label: 'Text', extensions: <String>['txt']),
    ],
  );
  if (location == null) {
    return null;
  }
  await File(location.path).writeAsBytes(bytes, flush: true);
  return location.path;
}
