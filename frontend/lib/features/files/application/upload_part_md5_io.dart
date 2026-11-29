import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:file_selector/file_selector.dart';

/// 桌面与移动端在独立 Isolate 中计算本地文件区间的 MD5，避免多 GB 续传对账阻塞 UI 主线程。
Future<String> computeUploadPartMd5(XFile file, int start, int end) async {
  final filePath = file.path;
  if (filePath.isNotEmpty) {
    final source = File(filePath);
    if (await source.exists()) {
      return Isolate.run(() async {
        final digest = await md5.bind(source.openRead(start, end)).first;
        return digest.toString().toLowerCase();
      });
    }
  }
  final digest = await md5.bind(file.openRead(start, end)).first;
  return digest.toString().toLowerCase();
}
