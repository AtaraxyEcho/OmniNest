import 'dart:typed_data';

/// 保存笔记字节；当前平台没有可用落盘通道时返回 null。
Future<String?> saveReaderNotesBytes({
  required String suggestedName,
  required Uint8List bytes,
}) async {
  return null;
}
