import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/features/files/data/file_download_url_cache.dart';

void main() {
  setUp(clearFileDownloadUrlCaches);
  tearDown(clearFileDownloadUrlCaches);

  test('缓存读写、LRU 淘汰与 TTL 过期行为符合预期', () {
    final now = DateTime.now();
    prewarmDownloadUrl('file-1', 'https://nest.example/dl/1', now);
    expect(
      readCachedDownloadUrl('file-1'),
      equals('https://nest.example/dl/1'),
    );
    expect(debugHasCachedDownloadUrl('file-1'), isTrue);

    // 超过 10 分钟 TTL 后自动失效并移除。
    prewarmDownloadUrl(
      'file-expired',
      'https://nest.example/dl/expired',
      now.subtract(const Duration(minutes: 11)),
    );
    expect(readCachedDownloadUrl('file-expired'), isNull);
    expect(debugHasCachedDownloadUrl('file-expired'), isFalse);

    // 写入超过 256 条上限时淘汰最久未使用的条目，近期命中的条目保留。
    for (var i = 0; i < 260; i++) {
      prewarmDownloadUrl('lru-$i', 'https://nest.example/dl/$i', now);
    }
    expect(readCachedDownloadUrl('lru-0'), isNull);
    expect(
      readCachedDownloadUrl('lru-259'),
      equals('https://nest.example/dl/259'),
    );
  });

  test('登出或换号清空缓存后，旧世代在途写回不会污染新会话缓存', () {
    final staleGen = currentFileDownloadCacheGeneration();
    final now = DateTime.now();
    prewarmDownloadUrl('shared-id', 'https://nest.example/old', now);
    putCachedTextPreview('shared-id', 'old-secret-text', now);
    rememberDownloadUrlFailure('failed-id', now);
    expect(isDownloadUrlNegativelyCached('failed-id'), isTrue);

    // 模拟登出/切换账号。
    clearFileDownloadUrlCaches();
    expect(currentFileDownloadCacheGeneration(), greaterThan(staleGen));
    expect(readCachedDownloadUrl('shared-id'), isNull);
    expect(readCachedTextPreview('shared-id'), isNull);
    expect(isDownloadUrlNegativelyCached('failed-id'), isFalse);

    // 旧世代异步回包必须全部被丢弃。
    prewarmDownloadUrl(
      'shared-id',
      'https://nest.example/leaked',
      now,
      expectedGeneration: staleGen,
    );
    putCachedTextPreview(
      'shared-id',
      'leaked-text',
      now,
      expectedGeneration: staleGen,
    );
    rememberDownloadUrlFailure('failed-id', now, expectedGeneration: staleGen);

    expect(readCachedDownloadUrl('shared-id'), isNull);
    expect(readCachedTextPreview('shared-id'), isNull);
    expect(isDownloadUrlNegativelyCached('failed-id'), isFalse);

    // 当前世代写入正常生效，且成功预热会清除旧负缓存。
    final currentGen = currentFileDownloadCacheGeneration();
    rememberDownloadUrlFailure(
      'recover-id',
      now,
      expectedGeneration: currentGen,
    );
    expect(isDownloadUrlNegativelyCached('recover-id'), isTrue);
    prewarmDownloadUrl(
      'recover-id',
      'https://nest.example/fresh',
      now,
      expectedGeneration: currentGen,
    );
    expect(isDownloadUrlNegativelyCached('recover-id'), isFalse);
    expect(
      readCachedDownloadUrl('recover-id'),
      equals('https://nest.example/fresh'),
    );
  });

  test('文本预览缓存支持有界写入与 5 分钟 TTL 过期', () {
    final now = DateTime.now();
    putCachedTextPreview('txt-ok', 'hello world', now);
    expect(readCachedTextPreview('txt-ok'), equals('hello world'));

    putCachedTextPreview(
      'txt-old',
      'stale preview',
      now.subtract(const Duration(minutes: 6)),
    );
    expect(readCachedTextPreview('txt-old'), isNull);
  });
}
