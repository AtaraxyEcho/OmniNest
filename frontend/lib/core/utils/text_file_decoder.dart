import 'dart:convert';
import 'dart:typed_data';

import 'package:gbk_codec/gbk_codec.dart';

/// 解码本地文本文件字节，兼容常见中文与 Unicode 编码。
///
/// 判定次序与 `TxtParserService._decodeText`、后端 `ReaderTextParser.detectCharset` 保持一致：
/// BOM/UTF-16 → 严格 UTF-8 → GBK → Latin-1。字幕、歌词（LRC/SRT/VTT）与纯文本都走这一份，
/// 避免同一条规则在各 feature 各写一遍后漂回。
///
/// `gbk` 的映射表以双字节 GBK 码元为键，逐字节查表永不命中（等价 Latin-1），
/// 必须使用同包内按双字节组合查表的 `gbk_bytes`。
String decodeTextFileBytes(Uint8List bytes) {
  if (bytes.length >= 3 &&
      bytes[0] == 0xEF &&
      bytes[1] == 0xBB &&
      bytes[2] == 0xBF) {
    return utf8.decode(bytes.sublist(3), allowMalformed: true);
  }
  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
    return _decodeUtf16(bytes.sublist(2), littleEndian: true);
  }
  if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
    return _decodeUtf16(bytes.sublist(2), littleEndian: false);
  }
  try {
    return utf8.decode(bytes, allowMalformed: false);
  } on FormatException {
    // 若仅因有界读取截断了末尾 1~3 字节的 UTF-8 多字节序列，裁掉残尾后仍按 UTF-8 解码，
    // 避免整份 UTF-8 字幕误落入 GBK 解码产生全文乱码。
    final trimmedLength = _trimTruncatedUtf8Tail(bytes);
    if (trimmedLength < bytes.length && trimmedLength > 0) {
      try {
        return utf8.decode(
          Uint8List.sublistView(bytes, 0, trimmedLength),
          allowMalformed: false,
        );
      } on FormatException {
        // 并非有效 UTF-8，继续走 GBK/Latin-1 回退。
      }
    }
    try {
      return gbk_bytes.decode(bytes);
    } on Object {
      return latin1.decode(bytes);
    }
  }
}

/// 裁掉字节流末尾不完整的 UTF-8 多字节序列（最多 3 字节）。
int _trimTruncatedUtf8Tail(Uint8List bytes) {
  final len = bytes.length;
  if (len == 0) return 0;
  var start = len - 1;
  final minIndex = len > 4 ? len - 4 : 0;
  while (start > minIndex && (bytes[start] & 0xC0) == 0x80) {
    start--;
  }
  final lead = bytes[start];
  int expectedLength;
  if ((lead & 0x80) == 0) {
    expectedLength = 1;
  } else if ((lead & 0xE0) == 0xC0) {
    expectedLength = 2;
  } else if ((lead & 0xF0) == 0xE0) {
    expectedLength = 3;
  } else if ((lead & 0xF8) == 0xF0) {
    expectedLength = 4;
  } else {
    return len;
  }
  return (len - start) < expectedLength ? start : len;
}

String _decodeUtf16(Uint8List bytes, {required bool littleEndian}) {
  final codeUnits = <int>[];
  for (var index = 0; index + 1 < bytes.length; index += 2) {
    final first = bytes[index];
    final second = bytes[index + 1];
    codeUnits.add(littleEndian ? first | (second << 8) : (first << 8) | second);
  }
  return String.fromCharCodes(codeUnits);
}
