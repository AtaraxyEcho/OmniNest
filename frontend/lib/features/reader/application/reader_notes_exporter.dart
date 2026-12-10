import 'dart:convert';
import 'dart:typed_data';

import 'package:omninest/features/reader/application/reader_notes_exporter_stub.dart'
    if (dart.library.js_interop) 'package:omninest/features/reader/application/reader_notes_exporter_web.dart'
    if (dart.library.io) 'package:omninest/features/reader/application/reader_notes_exporter_io.dart';

export 'package:omninest/features/reader/application/reader_notes_exporter_stub.dart'
    if (dart.library.js_interop) 'package:omninest/features/reader/application/reader_notes_exporter_web.dart'
    if (dart.library.io) 'package:omninest/features/reader/application/reader_notes_exporter_io.dart';

/// 导出笔记为纯文本文件；用户取消保存时返回 null。
Future<String?> saveReaderNotesText({
  required String suggestedName,
  required String content,
}) {
  return saveReaderNotesBytes(
    suggestedName: suggestedName,
    bytes: Uint8List.fromList(utf8.encode(content)),
  );
}
