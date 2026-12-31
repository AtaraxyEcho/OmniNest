import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/errors/error_codes.dart';
import 'package:omninest/core/security/encrypted_file_vault.dart';
import 'package:omninest/core/security/offline_key_store_base.dart';
import 'package:omninest/core/storage/local_database.dart';
import 'package:omninest/features/reader/data/epub_parser_service.dart';
import 'package:omninest/features/reader/data/local_book_cache.dart';
import 'package:omninest/features/reader/data/reader_api.dart';
import 'package:omninest/features/reader/data/reader_local_storage.dart';
import 'package:omninest/features/reader/data/reader_sync_queue.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/scroll_restore.dart';

import '../../support/test_offline_cipher.dart';

class _MockReaderApi extends Mock implements ReaderApi {}

class _FixedKeyStore implements OfflineKeyStore {
  final Uint8List _key = Uint8List.fromList(List<int>.generate(32, (i) => i));

  @override
  Future<OfflineMasterKey> readOrCreate(String userId) async =>
      OfflineMasterKey(keyId: 'master-v1', bytes: _key);

  @override
  Future<void> delete(String userId) async {}
}

Uint8List _minimalEpubBytes() {
  final archive = Archive();
  void addText(String path, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  addText('META-INF/container.xml', '''<?xml version="1.0"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>''');
  addText('OEBPS/content.opf', '''<?xml version="1.0" encoding="utf-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>Test EPUB</dc:title>
  </metadata>
  <manifest>
    <item id="ch1" href="ch1.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine><itemref idref="ch1"/></spine>
</package>''');
  addText(
    'OEBPS/ch1.xhtml',
    '<?xml version="1.0" encoding="utf-8"?><html xmlns="http://www.w3.org/1999/xhtml"><body><p>Hello EPUB</p></body></html>',
  );
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  group('Stage 1B Reader sync & resilience', () {
    late LocalDatabase db;
    late ReaderLocalStorage storage;
    late _MockReaderApi api;

    setUp(() {
      db = LocalDatabase(NativeDatabase.memory());
      final cipher = createTestOfflineCipher();
      storage = ReaderLocalStorage(db, textCipher: cipher, userId: 'user-1');
      api = _MockReaderApi();
      ReaderSyncQueue.init(db, textCipher: cipher, userId: 'user-1');
    });

    tearDown(() async {
      await db.close();
    });

    test('瞬时网络故障下进度行在退避期内保留且网络恢复可立即补传', () async {
      await ReaderSyncQueue.enqueueProgress(
        itemId: 'item-1',
        charOffset: 1200,
        progressPercent: 0.45,
        readingMode: 'page',
        chapterId: 'chapter_2',
      );
      when(
        () => api.updateProgress(
          itemId: any(named: 'itemId'),
          charOffset: any(named: 'charOffset'),
          progressPercent: any(named: 'progressPercent'),
          readingMode: any(named: 'readingMode'),
          chapterId: any(named: 'chapterId'),
          pageId: any(named: 'pageId'),
          pageIndex: any(named: 'pageIndex'),
          pageFingerprint: any(named: 'pageFingerprint'),
          sourceId: any(named: 'sourceId'),
          sourcePageIndex: any(named: 'sourcePageIndex'),
          catalogKey: any(named: 'catalogKey'),
          manifestVersion: any(named: 'manifestVersion'),
          intraPageOffset: any(named: 'intraPageOffset'),
          clientUpdatedAt: any(named: 'clientUpdatedAt'),
        ),
      ).thenThrow(
        const AppException(code: AppErrorCodes.networkError, message: '网络不可用'),
      );

      // 连续 4 轮瞬时失败（超过传统 3 次硬上限），进度行不得被删掉。
      for (var i = 0; i < 4; i++) {
        await ReaderSyncQueue.retryFailed(
          maxRetries: ReaderSyncQueue.maxTransientRetries,
          respectBackoff: false,
        );
        await ReaderSyncQueue.flush(api: api);
      }

      expect(await ReaderSyncQueue.failedCount(), 1);
      final rowsDuringOutage = await db.select(db.syncOperations).get();
      expect(rowsDuringOutage, hasLength(1));
      expect(rowsDuringOutage.single.retryCount, 4);

      // 退避未到期时定时 retryFailed(respectBackoff: true) 不立刻重试。
      await ReaderSyncQueue.retryFailed(
        maxRetries: ReaderSyncQueue.maxTransientRetries,
        respectBackoff: true,
        now: DateTime.now(),
      );
      expect(await ReaderSyncQueue.pendingCount(), 0);

      // 服务恢复 + 网络重连触发 respectBackoff: false 立即成功补传。
      when(
        () => api.updateProgress(
          itemId: any(named: 'itemId'),
          charOffset: any(named: 'charOffset'),
          progressPercent: any(named: 'progressPercent'),
          readingMode: any(named: 'readingMode'),
          chapterId: any(named: 'chapterId'),
          pageId: any(named: 'pageId'),
          pageIndex: any(named: 'pageIndex'),
          pageFingerprint: any(named: 'pageFingerprint'),
          sourceId: any(named: 'sourceId'),
          sourcePageIndex: any(named: 'sourcePageIndex'),
          catalogKey: any(named: 'catalogKey'),
          manifestVersion: any(named: 'manifestVersion'),
          intraPageOffset: any(named: 'intraPageOffset'),
          clientUpdatedAt: any(named: 'clientUpdatedAt'),
        ),
      ).thenAnswer((_) async {});

      await ReaderSyncQueue.retryFailed(
        maxRetries: ReaderSyncQueue.maxTransientRetries,
        respectBackoff: false,
      );
      await ReaderSyncQueue.flush(api: api);

      expect(await ReaderSyncQueue.failedCount(), 0);
      expect(await db.select(db.syncOperations).get(), isEmpty);
    });

    test('创建在途期间编辑批注，回包保留本地最新字段并同轮补发更新', () async {
      final createdAt = DateTime(2026, 12, 30);
      await storage.saveAnnotation(
        ReaderAnnotation(
          id: 'local-ann-1',
          readerItemId: 'item-1',
          chapterId: 'ch_1',
          startOffset: 10,
          endOffset: 25,
          highlightText: '原文片段',
          note: '初版批注',
          color: '#FFEB3B',
          style: 'highlight',
          createdAt: createdAt,
        ),
      );
      await ReaderSyncQueue.enqueueAnnotationCreate(
        localId: 'local-ann-1',
        itemId: 'item-1',
        chapterId: 'ch_1',
        startOffset: 10,
        endOffset: 25,
        highlightText: '原文片段',
        note: '初版批注',
        color: '#FFEB3B',
        style: 'highlight',
      );

      final createCompleter = Completer<ReaderAnnotation>();
      when(
        () => api.createAnnotation(
          itemId: 'item-1',
          chapterId: 'ch_1',
          startOffset: 10,
          endOffset: 25,
          highlightText: '原文片段',
          note: '初版批注',
          color: '#FFEB3B',
          style: 'highlight',
          clientOperationId: 'local-ann-1',
        ),
      ).thenAnswer((_) => createCompleter.future);

      when(
        () => api.updateAnnotation(
          'server-ann-1',
          note: '修改后的第二版批注',
          color: '#84B4D8',
          style: 'wavy',
          expectedVersion: 1,
        ),
      ).thenAnswer(
        (_) async => ReaderAnnotation(
          id: 'server-ann-1',
          readerItemId: 'item-1',
          chapterId: 'ch_1',
          startOffset: 10,
          endOffset: 25,
          highlightText: '原文片段',
          note: '修改后的第二版批注',
          color: '#84B4D8',
          style: 'wavy',
          createdAt: createdAt,
          version: 2,
        ),
      );

      final flushFuture = ReaderSyncQueue.flush(api: api);
      // 模拟创建 HTTP 在途期间用户在本地把批注改成第二版。
      await Future<void>.delayed(Duration.zero);
      await storage.updateAnnotation(
        'local-ann-1',
        note: '修改后的第二版批注',
        color: '#84B4D8',
        style: 'wavy',
      );

      createCompleter.complete(
        ReaderAnnotation(
          id: 'server-ann-1',
          readerItemId: 'item-1',
          chapterId: 'ch_1',
          startOffset: 10,
          endOffset: 25,
          highlightText: '原文片段',
          note: '初版批注',
          color: '#FFEB3B',
          style: 'highlight',
          createdAt: createdAt,
          version: 1,
        ),
      );

      await flushFuture;

      // 首轮创建回包后，SQLite 立即保留本地最新第二版内容而非被服务端 v1 覆盖。
      final afterCreate = await storage.loadAnnotationById('server-ann-1');
      expect(afterCreate, isNotNull);
      expect(afterCreate!.note, '修改后的第二版批注');
      expect(afterCreate.color, '#84B4D8');
      expect(afterCreate.style, 'wavy');
      expect(afterCreate.version, 1);

      // 下一轮 flush 携带 version=1 补发更新并回写 version=2。
      await ReaderSyncQueue.flush(api: api);

      final saved = await storage.loadAnnotationById('server-ann-1');
      expect(saved, isNotNull);
      expect(saved!.note, '修改后的第二版批注');
      expect(saved.color, '#84B4D8');
      expect(saved.style, 'wavy');
      expect(saved.version, 2);
      verify(
        () => api.updateAnnotation(
          'server-ann-1',
          note: '修改后的第二版批注',
          color: '#84B4D8',
          style: 'wavy',
          expectedVersion: 1,
        ),
      ).called(1);
    });
  });

  test('EpubParserService 归还租约后仍保留已缓存归档，不触发每章自毁重解', () async {
    final service = EpubParserService();
    final epubBytes = _minimalEpubBytes();

    final lease = await service.acquireLease();
    try {
      final chapter = await service.parseChapter(epubBytes, 'OEBPS/ch1.xhtml');
      expect(chapter, isNotNull);
      expect(service.cachedArchive, isNotNull);
    } finally {
      lease.release();
    }

    expect(service.cachedArchive, isNotNull, reason: '租约归还后归档缓存应保持有效，供后续切章复用');
    service.releaseArchive();
    expect(service.cachedArchive, isNull);
  });

  test('LocalBookCache 瞬时下载中断保留 .plain.part 以便续传，终态校验失败则清理', () async {
    final directory = await Directory.systemTemp.createTemp(
      'local-book-cache-resume-test-',
    );
    addTearDown(() async {
      if (await directory.exists()) {
        await directory.delete(recursive: true);
      }
    });
    final cache = LocalBookCache(
      userId: 'user-1',
      vault: EncryptedFileVault(keyStore: _FixedKeyStore(), chunkSize: 4096),
      cacheDirectoryResolver: (_) async => directory,
    );

    // 1. 瞬时中断：应保留已下载的 .plain.part 与 .resume.json。
    String? seenPartPath;
    await expectLater(
      cache.ensureCachedHandle(
        'item-resume',
        nativeDownloader: (path) async {
          seenPartPath = path;
          await File(path).writeAsBytes(Uint8List.fromList([1, 2, 3, 4]));
          await File('$path.resume.json').writeAsString('{"sizeBytes":100}');
          throw const AppException(
            code: 'READER_FILE_DOWNLOAD_INCOMPLETE',
            message: '下载未完成',
          );
        },
      ),
      throwsA(isA<AppException>()),
    );
    expect(seenPartPath, isNotNull);
    expect(await File(seenPartPath!).exists(), isTrue);
    expect(await File('$seenPartPath.resume.json').exists(), isTrue);

    // 2. 终态完整性错误：应清理 .plain.part 与 .resume.json。
    await expectLater(
      cache.ensureCachedHandle(
        'item-resume',
        nativeDownloader: (path) async {
          throw const AppException(
            code: 'READER_FILE_DIGEST_MISMATCH',
            message: '完整性校验失败',
          );
        },
      ),
      throwsA(isA<AppException>()),
    );
    expect(await File(seenPartPath!).exists(), isFalse);
    expect(await File('$seenPartPath.resume.json').exists(), isFalse);
  });

  testWidgets('ScrollRestore 短章（maxScrollExtent <= 0）在数帧内快速落位而非卡 180 帧', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            controller: controller,
            child: const SizedBox(height: 120),
          ),
        ),
      ),
    );

    final restore = ScrollRestore();
    addTearDown(restore.cancel);
    final settled = <bool>[];
    restore.start(
      scrollController: controller,
      targetOffsetBuilder: () => 0,
      onSettled: settled.add,
    );

    for (var i = 0; i < 12; i++) {
      SchedulerBinding.instance.scheduleFrame();
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(settled, isNotEmpty, reason: '单屏短章应在 12 帧内完成恢复');
    expect(settled.last, isTrue);
    expect(restore.shouldSuppressWrites, isFalse);
  });
}
