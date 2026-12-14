import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/environment.dart';
import 'package:omninest/core/network/api_client.dart';
import 'package:omninest/features/admin/domain/admin_operations.dart';
import 'package:omninest/features/files/data/file_api.dart';
import 'package:omninest/features/files/domain/file_type_utils.dart';
import 'package:omninest/features/video/domain/movie_library_models.dart';
import 'package:omninest/features/video/domain/movie_management_models.dart';
import 'package:omninest/features/video/domain/movie_playback_models.dart';

void main() {
  group('classifyForPreview 外部存储后缀回退', () {
    test('MIME 为 application/octet-stream 或为空时按扩展名准确识别预览类型', () {
      expect(
        classifyForPreview('application/octet-stream', 'report.pdf'),
        FilePreviewType.pdf,
      );
      expect(
        classifyForPreview('application/octet-stream', 'movie.mkv'),
        FilePreviewType.video,
      );
      expect(classifyForPreview(null, 'album.flac'), FilePreviewType.audio);
      expect(classifyForPreview('', 'README.md'), FilePreviewType.text);
      expect(
        classifyForPreview('application/octet-stream', 'photo.webp'),
        FilePreviewType.image,
      );
      expect(
        classifyForPreview('application/octet-stream', 'archive.7z'),
        FilePreviewType.unsupported,
      );
      expect(
        classifyForPreview('application/typescript', 'index.ts'),
        FilePreviewType.text,
      );
      expect(
        classifyForPreview('application/javascript', 'app.js'),
        FilePreviewType.text,
      );
      expect(
        classifyForPreview('application/octet-stream', 'clip.ts'),
        FilePreviewType.video,
      );
    });
  });

  group('FileApi.resolveRelativeContentUrl 子路径与绝对 URL 解析', () {
    test('根路径和子路径部署均按 (baseUrl, rawUrl) 顺序正确拼接', () {
      final rootApi = FileApi(
        ApiClient(
          const AppEnvironment(
            apiBaseUrl: 'https://nas.example.com/api/v1',
            wsBaseUrl: 'wss://nas.example.com/ws',
          ),
        ),
      );
      addTearDown(rootApi.close);
      expect(
        rootApi.resolveRelativeContentUrl(
          '/api/v1/external-files/public/content/tok',
        ),
        'https://nas.example.com/api/v1/external-files/public/content/tok',
      );

      final subpathApi = FileApi(
        ApiClient(
          const AppEnvironment(
            apiBaseUrl: 'https://nas.example.com/omninest/api/v1',
            wsBaseUrl: 'wss://nas.example.com/omninest/ws',
          ),
        ),
      );
      addTearDown(subpathApi.close);
      expect(
        subpathApi.resolveRelativeContentUrl(
          '/api/v1/external-files/public/content/tok',
        ),
        'https://nas.example.com/omninest/api/v1/external-files/public/content/tok',
      );
      expect(
        subpathApi.resolveRelativeContentUrl(
          'https://cdn.example.com/presigned?sig=1',
        ),
        'https://cdn.example.com/presigned?sig=1',
      );
    });
  });

  group('外部存储域模型字段反序列化', () {
    test('PlaybackPlan 解析滑动会话、存储源与 Web 降级原因', () {
      final plan = PlaybackPlan.fromJson({
        'mode': 'DIRECT',
        'streamUrl': '/api/v1/media/public/stream/ps1.abc.sig',
        'playbackSessionId': 'abc',
        'storageSourceKind': 'S3_EXTERNAL',
        'webFallbackReason': 'EXTERNAL_TRANSCODE_UNSUPPORTED',
        'canPromoteToManaged': true,
      });

      expect(plan.playbackSessionId, 'abc');
      expect(plan.storageSourceKind, 'S3_EXTERNAL');
      expect(plan.webFallbackReason, 'EXTERNAL_TRANSCODE_UNSUPPORTED');
      expect(plan.canPromoteToManaged, isTrue);
      expect(plan.isExternalSource, isTrue);
    });

    test('MovieVideoItem 解析 storageSourceKind 与 isExternalSource', () {
      final externalItem = MovieVideoItem.fromJson({
        'id': 'v-1',
        'fileNodeId': 'f-1',
        'title': 'Dune',
        'mediaType': 'MOVIE',
        'storageSourceKind': 'RCLONE_EXTERNAL',
      });
      final managedItem = MovieVideoItem.fromJson({
        'id': 'v-2',
        'fileNodeId': 'f-2',
        'title': 'Arrival',
        'mediaType': 'MOVIE',
      });

      expect(externalItem.storageSourceKind, 'RCLONE_EXTERNAL');
      expect(externalItem.isExternalSource, isTrue);
      expect(managedItem.storageSourceKind, 'MANAGED');
      expect(managedItem.isExternalSource, isFalse);
    });

    test('AdminStorageLocation 与 VideoStorageLocation 解析 S3 直连与预签名配置', () {
      final adminLocation = AdminStorageLocation.fromJson({
        'id': 'loc-1',
        'name': 'OSS Movies',
        'providerType': 'S3_EXTERNAL',
        'managementMode': 'READ_ONLY',
        'mountKey': 'ext:acc-1',
        'relativeRoot': 'movies',
        'scopeType': 'SYSTEM',
        'enabled': true,
        'healthStatus': 'AVAILABLE',
        'nodeId': 'node-1',
        'externalAccountId': 'acc-1',
        'directAccessible': true,
        'presignTtlSeconds': 10800,
      });
      expect(adminLocation.isRemote, isTrue);
      expect(adminLocation.isS3External, isTrue);
      expect(adminLocation.externalAccountId, 'acc-1');
      expect(adminLocation.directAccessible, isTrue);
      expect(adminLocation.presignTtlSeconds, 10800);

      final videoLocation = VideoStorageLocation.fromJson({
        'id': 'loc-2',
        'name': 'OpenList Cloud',
        'providerType': 'RCLONE_EXTERNAL',
        'mountKey': 'ext:acc-2',
        'relativeRoot': '.',
        'scopeType': 'SYSTEM',
        'enabled': true,
        'healthStatus': 'AVAILABLE',
        'externalAccountId': 'acc-2',
      });
      expect(videoLocation.isRemote, isTrue);
      expect(videoLocation.isRcloneExternal, isTrue);
      expect(videoLocation.available, isTrue);
      expect(videoLocation.presignTtlSeconds, 7200);
    });
  });
}
