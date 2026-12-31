import 'dart:typed_data';

/// Web 端无本地文件系统，系统媒体封面落盘为空实现。
Future<Uri?> stageReaderTtsCoverFileUri({
  required String itemId,
  required Future<Uint8List?> Function() loadCoverBytes,
}) async => null;

/// Web 端无本地临时封面文件，登出清理为空实现。
Future<void> clearStagedReaderTtsCoverFiles() async {}
