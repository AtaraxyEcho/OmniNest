import 'package:crypto/crypto.dart';
import 'package:file_selector/file_selector.dart';

/// Web 端或无 dart:io 环境回退至流式分片 MD5 计算。
Future<String> computeUploadPartMd5(XFile file, int start, int end) async {
  final digest = await md5.bind(file.openRead(start, end)).first;
  return digest.toString().toLowerCase();
}
