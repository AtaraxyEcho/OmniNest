import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/environment.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/errors/error_codes.dart';
import 'package:omninest/core/network/api_client.dart';
import 'package:omninest/features/files/data/file_api.dart';

void main() {
  FileApi capturedApi(_CapturingHttpClientAdapter adapter) {
    final api = FileApi(
      ApiClient(
        const AppEnvironment(
          apiBaseUrl: 'http://localhost:8080/api/v1',
          wsBaseUrl: 'ws://localhost:8080/ws',
        ),
        httpClientAdapter: adapter,
      ),
    );
    addTearDown(api.close);
    return api;
  }

  test('create external storage sends structured credentials', () async {
    final adapter = _CapturingHttpClientAdapter(
      body: {
        'code': 200,
        'data': {
          'id': 'storage-1',
          'provider': 'S3',
          'displayName': '家庭存储',
          'credentialsConfigured': true,
          'status': 'ACTIVE',
        },
      },
    );
    final api = capturedApi(adapter);

    final account = await api.createExternalStorage(
      provider: 'S3',
      displayName: '家庭存储',
      encryptedCredentials: '{"access_key_id":"key"}',
    );

    expect(adapter.lastMethod, 'POST');
    expect(adapter.lastPath, '/external-storages');
    expect(adapter.lastData, {
      'provider': 'S3',
      'displayName': '家庭存储',
      'encryptedCredentials': '{"access_key_id":"key"}',
    });
    expect(account.id, 'storage-1');
    expect(account.credentialsConfigured, isTrue);
  });
  test(
    'OAuth restart uses connector and account without exposing credentials',
    () async {
      final adapter = _CapturingHttpClientAdapter(
        body: {
          'code': 200,
          'data': {'authorizationUrl': 'https://example.com/oauth'},
        },
      );
      final api = capturedApi(adapter);

      final url = await api.startExternalOAuth(
        connectorCode: 'GDRIVE',
        accountId: 'storage/1',
      );

      expect(adapter.lastMethod, 'POST');
      expect(adapter.lastPath, '/external-connectors/GDRIVE/oauth/start');
      expect(adapter.lastQueryParameters, {'accountId': 'storage/1'});
      expect(adapter.lastData, isNull);
      expect(url, 'https://example.com/oauth');
    },
  );
  test(
    'external browse page sends path and pagination and maps metadata',
    () async {
      final adapter = _CapturingHttpClientAdapter(
        body: {
          'code': 200,
          'data': {
            'items': [
              {
                'name': 'a.jpg',
                'path': '/media/a.jpg',
                'isDir': false,
                'sizeBytes': 4,
              },
            ],
            'page': 1,
            'size': 1,
            'totalElements': 3,
            'totalPages': 3,
          },
        },
      );
      final api = capturedApi(adapter);

      final result = await api.browseExternalStoragePage(
        'storage/1',
        '/media',
        page: 1,
        size: 1,
      );

      expect(adapter.lastMethod, 'GET');
      expect(adapter.lastPath, '/external-storages/storage%2F1/browse');
      expect(adapter.lastQueryParameters, {
        'path': '/media',
        'page': 1,
        'size': 1,
      });
      expect(result.items.single.name, 'a.jpg');
      expect(result.meta.page, 1);
      expect(result.meta.totalElements, 3);
      expect(result.meta.totalPages, 3);
    },
  );
  test(
    'external import sends source and explicit personal target space',
    () async {
      final adapter = _CapturingHttpClientAdapter(
        body: {
          'code': 200,
          'data': {
            'id': 'import-1',
            'externalAccountId': 'storage-1',
            'sourcePath': '/media/a.jpg',
            'sourceKind': 'FILE',
            'status': 'QUEUED',
          },
        },
      );
      final api = capturedApi(adapter);

      final task = await api.createImportTask(
        'storage-1',
        sourcePath: '/media/a.jpg',
        sourceKind: 'FILE',
        spaceType: 'PERSONAL',
      );

      expect(adapter.lastMethod, 'POST');
      expect(adapter.lastPath, '/external-storages/storage-1/import');
      expect(adapter.lastData, {
        'sourcePath': '/media/a.jpg',
        'sourceKind': 'FILE',
        'spaceType': 'PERSONAL',
      });
      expect(task.id, 'import-1');
      expect(task.status, 'QUEUED');
    },
  );
  test('reprocess submits the existing file without creating a copy', () async {
    final adapter = _CapturingHttpClientAdapter(
      body: {
        'code': 200,
        'data': {
          'id': 'file-1',
          'parentId': null,
          'nodeType': 'VIDEO',
          'name': 'movie.mkv',
          'normalizedPath': '/movie.mkv',
          'mimeType': 'video/x-matroska',
          'sizeBytes': 4,
          'updatedAt': '2026-05-19T12:00:00Z',
        },
      },
    );
    final api = capturedApi(adapter);

    final node = await api.reprocessFile('file-1');

    expect(adapter.lastMethod, 'POST');
    expect(adapter.lastPath, '/files/file-1/reprocess');
    expect(adapter.lastData, isNull);
    expect(node.id, 'file-1');
  });
  test('ordinary copy can explicitly target personal space', () async {
    final adapter = _CapturingHttpClientAdapter(
      body: {
        'code': 200,
        'data': {
          'id': 'copy-1',
          'parentId': null,
          'nodeType': 'FILE',
          'name': 'a.bin',
          'normalizedPath': '/a.bin',
          'sizeBytes': 4,
          'updatedAt': '2026-05-19T12:00:00Z',
        },
      },
    );
    final api = capturedApi(adapter);

    final node = await api.copyFile(fileId: 'file-1', spaceType: 'PERSONAL');

    expect(adapter.lastMethod, 'POST');
    expect(adapter.lastPath, '/files/file-1/copy');
    expect(adapter.lastData, {'targetParentId': null, 'spaceType': 'PERSONAL'});
    expect(node.id, 'copy-1');
  });

  test(
    'share transfer posts only share ID and optional target parent',
    () async {
      final adapter = _CapturingHttpClientAdapter(
        body: {
          'code': 200,
          'data': {
            'targetNodeId': 'copy-1',
            'name': 'a.bin',
            'nodeType': 'FILE',
            'sizeBytes': 4,
          },
        },
      );
      final api = capturedApi(adapter);

      final result = await api.transferShare(shareId: 'share/1');

      expect(adapter.lastMethod, 'POST');
      expect(adapter.lastPath, '/files/shares/share%2F1/transfer');
      expect(adapter.lastQueryParameters, isEmpty);
      expect(adapter.lastData, isEmpty);
      expect(adapter.lastData, isNot(contains('token')));
      expect(adapter.lastData, isNot(contains('shareCode')));
      expect(adapter.lastData, isNot(contains('password')));
      expect(result.targetNodeId, 'copy-1');
    },
  );

  test(
    'share transfer rejects a response without the created node ID',
    () async {
      final adapter = _CapturingHttpClientAdapter(
        body: {
          'code': 200,
          'data': {'name': 'a.bin', 'nodeType': 'FILE', 'sizeBytes': 4},
        },
      );
      final api = capturedApi(adapter);

      await expectLater(
        api.transferShare(shareId: 'share-1', targetParentId: 'target-1'),
        throwsA(
          isA<AppException>().having(
            (error) => error.code,
            'code',
            AppErrorCodes.invalidResponse,
          ),
        ),
      );
      expect(adapter.lastData, {'targetParentId': 'target-1'});
    },
  );
}

class _CapturingHttpClientAdapter implements HttpClientAdapter {
  _CapturingHttpClientAdapter({
    this.body = const {'code': 200, 'message': 'success', 'data': {}},
  });

  final Map<String, dynamic> body;
  String? lastMethod;
  String? lastPath;
  Map<String, dynamic>? lastQueryParameters;
  Object? lastData;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastMethod = options.method;
    lastPath = options.path;
    lastQueryParameters = Map<String, dynamic>.from(options.queryParameters);
    lastData = options.data;
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
