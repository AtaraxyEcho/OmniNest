import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/features/photos/domain/photo.dart';

void main() {
  test('copyWith 仅覆盖收藏标志并保持不变字段', () {
    final photo = PhotoItem.fromJson(<String, dynamic>{
      'id': 'photo-1',
      'fileNodeId': 'file-1',
      'title': 'a.jpg',
      'favorite': false,
      'sourceUrl': 'https://example.test/a.jpg?sig=1',
      'width': 100,
      'height': 50,
    });
    final liked = photo.copyWith(favorite: true);
    expect(liked.favorite, isTrue);
    expect(liked.sourceUrl, photo.sourceUrl);
    expect(liked.width, 100);
    expect(identical(photo, photo.copyWith(favorite: false)), isTrue);
  });

  test('源图缓存键取对象路径，换编辑产物必须换键', () {
    PhotoItem build(String url) => PhotoItem.fromJson(<String, dynamic>{
      'id': 'photo-source',
      'fileNodeId': 'file-source',
      'title': 'source.jpg',
      'sourceUrl': url,
    });

    final signed = build(
      'https://example.test/files/source.jpg?signature=temporary',
    );
    expect(signed.sourceUrl, contains('/files/source.jpg'));
    expect(
      signed.sourceCacheKey,
      startsWith('photo-source:photo-source:/files/source.jpg'),
    );
    expect(
      build(
        'https://example.test/files/source.jpg?signature=temporary',
      ).sourceCacheKey,
      signed.sourceCacheKey,
    );

    // 签名轮换必须换键，否则已失败的 ImageProvider 不会重新加载。
    expect(
      build(
        'https://example.test/files/source.jpg?signature=refreshed',
      ).sourceCacheKey,
      isNot(signed.sourceCacheKey),
    );
    // 编辑或回滚版本后地址指向另一个文件，键必须随之改变，
    // 否则缓存继续命中未编辑原图，表现为「编辑保存成功但大图没变」。
    expect(
      build(
        'https://example.test/files/edited.jpg?signature=temporary',
      ).sourceCacheKey,
      isNot(signed.sourceCacheKey),
    );
  });

  test('照片详情只暴露稳定图像分析分类并兼容旧结构', () {
    final photo = PhotoItem.fromJson(<String, dynamic>{
      'id': 'photo-1',
      'fileNodeId': 'file-1',
      'title': 'photo.jpg',
      'providerMetadata': <String, dynamic>{
        'sceneLabels': <Object>[
          'Cat',
          <String, dynamic>{'name': 'Nature', 'confidence': 0.9},
          '',
          'Cat',
        ],
        'rawSceneLabels': <Object>[
          <String, dynamic>{'name': 'veterinarians office', 'confidence': 0.8},
        ],
      },
    });

    expect(photo.sceneLabels, <String>['Cat', 'Nature']);
    expect(photo.sceneLabels, isNot(contains('veterinarians office')));
  });

  test('照片详情按命名空间读取图像分析标签', () {
    final photo = PhotoItem.fromJson(<String, dynamic>{
      'id': 'photo-2',
      'fileNodeId': 'file-2',
      'title': 'cat.jpg',
      'contentAnalysis': <String, dynamic>{
        'status': 'SUCCEEDED',
        'pipelineVersion': 'content-analysis-v2',
        'ocrText': '发票号码 12345',
        'labels': <Object>[
          <String, dynamic>{
            'id': 'label-1',
            'namespace': 'SUBJECT',
            'code': 'cat',
            'confidence': 0.91,
            'source': 'coco',
            'state': 'AUTO',
            'boxes': <Object>[],
          },
          <String, dynamic>{
            'id': 'label-2',
            'namespace': 'SCENE',
            'code': 'office',
            'confidence': 0.88,
            'source': 'places365',
            'state': 'AUTO',
            'boxes': <Object>[],
          },
        ],
      },
    });

    expect(photo.contentAnalysis, isNotNull);
    expect(
      photo.contentAnalysis!.labelsByNamespace['SUBJECT']!.single.code,
      'cat',
    );
    expect(
      photo.contentAnalysis!.labelsByNamespace['SCENE']!.single.code,
      'office',
    );
    expect(photo.contentAnalysis!.hasOcrText, isTrue);
    expect(photo.contentAnalysis!.ocrText, '发票号码 12345');
  });

  test('照片详情按国家省市区生成可读地点', () {
    final photo = PhotoItem(
      id: 'photo-1',
      fileNodeId: 'file-1',
      title: 'photo.jpg',
      format: 'jpg',
      fileSize: 1,
      metadataStatus: 'MATCHED',
      favorite: false,
      createdAt: DateTime(2026),
      gpsLocation: const <String, dynamic>{
        'country': '中国',
        'state': '上海市',
        'city': '上海市',
        'district': '浦东新区',
      },
    );

    expect(photo.locationDisplay(), '中国 · 上海市 · 浦东新区');
    expect(photo.locationDisplay(preferZh: true), '中国 · 上海市 · 浦东新区');
  });

  test('位置显示按语言优先取中英文字段并逐项回退', () {
    final photo = PhotoItem(
      id: 'photo-1',
      fileNodeId: 'file-1',
      title: 'photo.jpg',
      format: 'jpg',
      fileSize: 1,
      metadataStatus: 'MATCHED',
      favorite: false,
      createdAt: DateTime(2026),
      gpsLocation: const <String, dynamic>{
        'country': 'Switzerland',
        'countryZh': '瑞士',
        'state': 'Bern',
        'city': 'Bern',
        'cityZh': '伯尔尼',
      },
    );

    expect(photo.locationDisplay(), 'Switzerland · Bern');
    // 省级中文名缺失时按字段回退英文，其余字段仍用中文。
    expect(photo.locationDisplay(preferZh: true), '瑞士 · Bern · 伯尔尼');
  });

  test('中文字段缺失时回退英文字段与显示名', () {
    final noZh = PhotoItem(
      id: 'photo-1',
      fileNodeId: 'file-1',
      title: 'photo.jpg',
      format: 'jpg',
      fileSize: 1,
      metadataStatus: 'MATCHED',
      favorite: false,
      createdAt: DateTime(2026),
      gpsLocation: const <String, dynamic>{
        'country': 'Switzerland',
        'city': 'Bern',
      },
    );
    expect(noZh.locationDisplay(preferZh: true), 'Switzerland · Bern');

    final displayNameOnly = PhotoItem(
      id: 'photo-2',
      fileNodeId: 'file-2',
      title: 'photo.jpg',
      format: 'jpg',
      fileSize: 1,
      metadataStatus: 'MATCHED',
      favorite: false,
      createdAt: DateTime(2026),
      gpsLocation: const <String, dynamic>{
        'displayName': 'Lauterbrunnen, Switzerland',
        'displayNameZh': '劳特布龙嫩，瑞士',
      },
    );
    expect(displayNameOnly.locationDisplay(), 'Lauterbrunnen, Switzerland');
    expect(displayNameOnly.locationDisplay(preferZh: true), '劳特布龙嫩，瑞士');
  });

  test('缩略图缓存键随签名版本变化', () {
    final first = PhotoItem(
      id: 'photo-1',
      fileNodeId: 'file-1',
      title: 'photo.jpg',
      format: 'jpg',
      fileSize: 1,
      metadataStatus: 'MATCHED',
      favorite: false,
      createdAt: DateTime(2026),
      coverUrl: 'http://minio.local/photos/thumb.jpg?token=first',
    );
    final renewed = PhotoItem(
      id: 'photo-1',
      fileNodeId: 'file-1',
      title: 'photo.jpg',
      format: 'jpg',
      fileSize: 1,
      metadataStatus: 'MATCHED',
      favorite: false,
      createdAt: DateTime(2026),
      coverUrl: 'http://minio.local/photos/thumb.jpg?token=second',
    );

    expect(
      first.coverCacheKey,
      startsWith('photo-cover:photo-1:/photos/thumb.jpg'),
    );
    expect(first.coverCacheKey, isNot(renewed.coverCacheKey));
  });

  test('下载文件名在标题缺扩展名时按格式补全', () {
    PhotoItem buildPhoto(String title, String format) {
      return PhotoItem(
        id: 'photo-1',
        fileNodeId: 'file-1',
        title: title,
        format: format,
        fileSize: 1,
        metadataStatus: 'MATCHED',
        favorite: false,
        createdAt: DateTime(2026),
      );
    }

    expect(buildPhoto('Summer', 'JPEG').downloadFileName, 'Summer.jpeg');
    expect(buildPhoto('Summer.jpg', 'JPEG').downloadFileName, 'Summer.jpg');
    expect(buildPhoto('Summer.HEIC', 'HEIC').downloadFileName, 'Summer.HEIC');
    expect(buildPhoto('Summer', '').downloadFileName, 'Summer');
  });
}
