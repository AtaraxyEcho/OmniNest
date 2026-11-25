import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/environment.dart';
import 'package:omninest/core/network/api_client.dart';
import 'package:omninest/features/backdrop/data/app_backdrop_api.dart';
import 'package:omninest/features/backdrop/data/app_backdrop_file_picker.dart';

void main() {
  test('Web 背景文件每次上传尝试都创建新的读取流', () async {
    var openCount = 0;
    final file = BackdropPickedFile(
      name: 'retry.png',
      size: 1,
      readStreamFactory: () => Stream.value([++openCount]),
    );

    expect(await file.readStream!.toList(), [
      [1],
    ]);
    expect(await file.readStream!.toList(), [
      [2],
    ]);
    expect(openCount, 2);
  });

  test(
    'BackdropApi.upload 按需调用 readStreamFactory，不在构造 MultipartFile 时预先消费流',
    () async {
      var openCount = 0;
      var drainedBytes = 0;
      final adapter = _CapturingUploadAdapter(
        onStream: (stream) async {
          await for (final chunk in stream!) {
            drainedBytes += chunk.length;
          }
        },
      );
      final api = BackdropApi(
        ApiClient(
          const AppEnvironment(
            apiBaseUrl: 'http://localhost:8080/api/v1',
            wsBaseUrl: 'ws://localhost:8080/ws',
          ),
          httpClientAdapter: adapter,
        ),
      );
      final file = BackdropPickedFile(
        name: 'wall.png',
        size: 4,
        readStreamFactory: () {
          openCount++;
          return Stream.value([1, 2, 3, 4]);
        },
      );

      final asset = await api.upload(file);

      expect(asset.id, 'asset-1');
      expect(openCount, 1);
      expect(drainedBytes, greaterThan(4));
    },
  );
}

class _CapturingUploadAdapter implements HttpClientAdapter {
  _CapturingUploadAdapter({required this.onStream});

  final Future<void> Function(Stream<Uint8List>? stream) onStream;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    await onStream(requestStream);
    return ResponseBody.fromString(
      jsonEncode({
        'code': 200,
        'message': 'success',
        'data': {
          'id': 'asset-1',
          'title': 'wall.png',
          'mediaType': 'image',
          'status': 'READY',
          'fileSize': 4,
        },
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
