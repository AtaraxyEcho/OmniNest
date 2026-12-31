import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/errors/error_codes.dart';
import 'package:omninest/core/security/offline_text_cipher.dart';
import 'package:omninest/core/storage/local_database.dart';
import 'package:omninest/features/reader/data/reader_api.dart';
import 'package:omninest/features/reader/data/reader_local_storage.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';

part 'reader_sync_queue_flush.dart';
part 'reader_sync_queue_payload.dart';

/// 阅读器离线同步队列
///
/// 统一处理进度、书签、标注、笔记的离线写入和在线同步。
/// 业内主流方案（Kindle、Apple Books、微信读书）：
/// 所有用户数据写入本地优先，异步同步服务端，失败不阻塞。
class ReaderSyncQueue {
  static LocalDatabase? _db;
  static OfflineTextCipher? _textCipher;
  static String? _userId;

  /// 操作重试上限，超过后非瞬时失败的进度行按过期数据清理。
  static const int maxOperationRetries = 3;

  /// 瞬时网络/服务不可用故障的最大退避重试次数（指数退避，可跨越数小时宕机）。
  static const int maxTransientRetries = 20;

  /// 瞬时故障操作 ID 集合与下次允许重试时间（进程内退避，避免 30s 定时轮询 90s 内打满上限）。
  static final Set<int> _transientFailedOpIds = <int>{};
  static final Map<int, DateTime> _nextRetryAtByOpId = <int, DateTime>{};

  /// 单批重放的 reader 操作数上限。
  static const int maxOperationBatch = 50;

  /// 操作类型常量
  static const opProgress = 'reader.progress';
  static const opBookmarkCreate = 'reader.bookmark.create';
  static const opBookmarkDelete = 'reader.bookmark.delete';
  static const opAnnotationCreate = 'reader.annotation.create';
  static const opAnnotationUpdate = 'reader.annotation.update';
  static const opAnnotationDelete = 'reader.annotation.delete';
  static const opNoteCreate = 'reader.note.create';
  static const opNoteUpdate = 'reader.note.update';
  static const opNoteDelete = 'reader.note.delete';
  static const opSessionCreate = 'reader.session.create';
  static const _readerOperationTypes = [
    opProgress,
    opBookmarkCreate,
    opBookmarkDelete,
    opAnnotationCreate,
    opAnnotationUpdate,
    opAnnotationDelete,
    opNoteCreate,
    opNoteUpdate,
    opNoteDelete,
    opSessionCreate,
  ];

  static const _deleteOperationTypes = [
    opBookmarkDelete,
    opAnnotationDelete,
    opNoteDelete,
  ];

  /// 需要加密载荷的操作：只有这些类型的 JSON 里含自由文本。
  static const Set<String> _encryptedOperationTypes = {
    opBookmarkCreate,
    opAnnotationCreate,
    opAnnotationUpdate,
    opNoteCreate,
    opNoteUpdate,
  };

  /// 必须绑定登录用户才能落库的操作：空 userId 的行登出时清理不到，
  /// 且会被下一个匿名上下文误当作自己的积压。
  static const Set<String> _userBoundOperationTypes = {
    opBookmarkCreate,
    opBookmarkDelete,
    opAnnotationCreate,
    opAnnotationUpdate,
    opAnnotationDelete,
    opNoteCreate,
    opNoteUpdate,
    opNoteDelete,
  };

  /// "服务端已经没有这条记录"的业务错误名（后端 `ErrorCode` 枚举名）。
  ///
  /// 书签/批注/笔记的删除入口都以 `MEDIA_NOT_FOUND` 报缺失，`NOT_FOUND` 与
  /// `BOOK_NOT_FOUND` 是条目本身已不在时的返回；三者对删除来说都是目标状态已达成。
  static const _alreadyGoneErrorNames = {
    'NOT_FOUND',
    'MEDIA_NOT_FOUND',
    'BOOK_NOT_FOUND',
  };

  /// 初始化同步队列（必须在使用前调用）。
  ///
  /// [textCipher]/[userId] 用于回写替换路径的敏感列加密，与
  /// ReaderLocalStorage 主实例保持一致；为空时按明文写入（Web 平台）。
  static void init(
    LocalDatabase database, {
    OfflineTextCipher? textCipher,
    String? userId,
  }) {
    _db = database;
    _textCipher = textCipher;
    _userId = userId;
    _transientFailedOpIds.clear();
    _nextRetryAtByOpId.clear();
  }

  static LocalDatabase get _database {
    final database = _db;
    if (database != null) return database;
    throw StateError(
      'ReaderSyncQueue not initialized. '
      'Call ReaderSyncQueue.init(database) first.',
    );
  }

  /// 队列行的账号归属：共享书籍在不同账号下复用同一个 itemId，重放必须只发
  /// 当前账号积压的操作，否则换号后会把上一个账号的位置与笔记写到新账号名下。
  /// 未登录（init 未传 userId）时按写入用的 `''` 精确匹配：既读得到匿名期积压的
  /// 行，也不会把具名账号的积压用匿名上下文发出去、或在清库时一并删掉。
  static Expression<bool> _ownedByCurrentUser(GeneratedColumn<String> column) =>
      column.equals(_userId ?? '');

  static Future<void> _deleteOwnedOperations(Iterable<int> ids) async {
    if (ids.isEmpty) {
      return;
    }
    for (final id in ids) {
      _transientFailedOpIds.remove(id);
      _nextRetryAtByOpId.remove(id);
    }
    await (_database.delete(_database.syncOperations)
      ..where((table) => table.id.isIn(ids))).go();
  }

  // ── 入队操作 ──

  /// 入队进度同步
  ///
  /// 同一本书只保留最新一条待同步进度：合并判据是**记录时刻**，不是入队顺序。
  /// 慢请求超时后才失败的那一条记录时刻更早，按入队顺序合并会让它删掉队列里
  /// 更新的一行，新位置从此永不补传；服务端围栏救不到这一步，因为它发生在发网之前。
  static Future<void> enqueueProgress({
    required String itemId,
    required int charOffset,
    required double progressPercent,
    required String readingMode,
    String? chapterId,
    String? pageId,
    int? pageIndex,
    String? pageFingerprint,
    String? sourceId,
    int? sourcePageIndex,
    String? catalogKey,
    int? manifestVersion,
    double? intraPageOffset,
    DateTime? clientUpdatedAt,
  }) async {
    final hasNewerRow = await _supersedePendingProgress(
      itemId,
      reportedAt: clientUpdatedAt,
    );
    if (hasNewerRow) {
      return;
    }
    await _enqueue(opProgress, {
      'itemId': itemId,
      'charOffset': charOffset,
      'progressPercent': progressPercent,
      'readingMode': readingMode,
      if (chapterId != null) 'chapterId': chapterId,
      if (pageId != null) 'pageId': pageId,
      if (pageIndex != null) 'pageIndex': pageIndex,
      if (pageFingerprint != null) 'pageFingerprint': pageFingerprint,
      if (sourceId != null) 'sourceId': sourceId,
      if (sourcePageIndex != null) 'sourcePageIndex': sourcePageIndex,
      if (catalogKey != null) 'catalogKey': catalogKey,
      if (manifestVersion != null) 'manifestVersion': manifestVersion,
      if (intraPageOffset != null) 'intraPageOffset': intraPageOffset,
      if (clientUpdatedAt != null)
        'clientUpdatedAt': clientUpdatedAt.toUtc().toIso8601String(),
    });
  }

  /// 入队创建书签
  static Future<void> enqueueBookmarkCreate({
    required String localId,
    required String itemId,
    required int charOffset,
    required double progressPercent,
    String? chapterId,
    String? note,
  }) async {
    await _enqueue(opBookmarkCreate, {
      'localId': localId,
      'itemId': itemId,
      'chapterId': chapterId,
      'charOffset': charOffset,
      'progressPercent': progressPercent,
      'note': note,
    });
  }

  /// 入队删除书签
  static Future<void> enqueueBookmarkDelete({
    required String bookmarkId,
  }) async {
    await _enqueue(opBookmarkDelete, {'bookmarkId': bookmarkId});
  }

  /// 入队创建标注
  static Future<void> enqueueAnnotationCreate({
    required String localId,
    required String itemId,
    String? chapterId,
    required int startOffset,
    required int endOffset,
    String? highlightText,
    String? note,
    String? color,
    String? style,
  }) async {
    await _enqueue(opAnnotationCreate, {
      'localId': localId,
      'itemId': itemId,
      'chapterId': chapterId,
      'startOffset': startOffset,
      'endOffset': endOffset,
      'highlightText': highlightText,
      'note': note,
      'color': color ?? '#FFEB3B',
      if (style != null) 'style': style,
    });
  }

  /// 入队更新标注
  static Future<void> enqueueAnnotationUpdate({
    required String annotationId,
    String? note,
    String? color,
    String? style,
  }) async {
    await _enqueue(opAnnotationUpdate, {
      'annotationId': annotationId,
      'note': note,
      'color': color,
      if (style != null) 'style': style,
    });
  }

  /// 入队删除标注
  static Future<void> enqueueAnnotationDelete({
    required String annotationId,
  }) async {
    await _enqueue(opAnnotationDelete, {'annotationId': annotationId});
  }

  /// 入队创建笔记
  static Future<void> enqueueNoteCreate({
    required String localId,
    required String itemId,
    int? charOffset,
    String? title,
    required String content,
  }) async {
    await _enqueue(opNoteCreate, {
      'localId': localId,
      'itemId': itemId,
      'charOffset': charOffset,
      'title': title,
      'content': content,
    });
  }

  /// 入队更新笔记
  static Future<void> enqueueNoteUpdate({
    required String noteId,
    String? title,
    required String content,
  }) async {
    await _enqueue(opNoteUpdate, {
      'noteId': noteId,
      'title': title,
      'content': content,
    });
  }

  /// 入队删除笔记
  static Future<void> enqueueNoteDelete({required String noteId}) async {
    await _enqueue(opNoteDelete, {'noteId': noteId});
  }

  /// 取消尚未同步的本地书签创建操作。
  static Future<void> cancelPendingBookmarkCreate({required String localId}) {
    return _deletePendingCreateOperation(
      type: opBookmarkCreate,
      localId: localId,
    );
  }

  /// 取消尚未同步的本地标注创建操作。
  static Future<void> cancelPendingAnnotationCreate({required String localId}) {
    return _deletePendingCreateOperation(
      type: opAnnotationCreate,
      localId: localId,
    );
  }

  /// 取消尚未同步的本地笔记创建操作。
  static Future<void> cancelPendingNoteCreate({required String localId}) {
    return _deletePendingCreateOperation(type: opNoteCreate, localId: localId);
  }

  /// 更新尚未同步的本地标注创建载荷。
  static Future<void> updatePendingAnnotationCreate({
    required String localId,
    String? note,
    String? color,
    String? style,
  }) async {
    await _updatePendingCreatePayload(
      type: opAnnotationCreate,
      localId: localId,
      update: (payload) {
        if (note != null) {
          payload['note'] = note;
        }
        if (color != null) {
          payload['color'] = color;
        }
        if (style != null) {
          payload['style'] = style;
        }
      },
    );
  }

  /// 更新尚未同步的本地笔记创建载荷。
  static Future<void> updatePendingNoteCreate({
    required String localId,
    String? title,
    required String content,
  }) async {
    await _updatePendingCreatePayload(
      type: opNoteCreate,
      localId: localId,
      update: (payload) {
        payload['title'] = title;
        payload['content'] = content;
      },
    );
  }

  /// 入队阅读会话
  static Future<void> enqueueSessionCreate({
    required String clientSessionId,
    required String itemId,
    required String startedAt,
    required String endedAt,
    required int durationSeconds,
  }) async {
    await _enqueue(opSessionCreate, {
      'clientSessionId': clientSessionId,
      'itemId': itemId,
      'startedAt': startedAt,
      'endedAt': endedAt,
      'durationSeconds': durationSeconds,
    });
  }

  /// 通用入队
  static Future<void> _enqueue(String type, Map<String, dynamic> data) async {
    if (_userBoundOperationTypes.contains(type) &&
        (_userId == null || _userId!.isEmpty)) {
      throw StateError('阅读同步队列未绑定登录用户，拒绝写入同步项');
    }
    if (_encryptedOperationTypes.contains(type) && _textCipher == null) {
      // 无加密器时不再退化为明文落库；Web 生产环境使用标签页会话密钥。
      throw StateError('阅读同步队列缺少敏感列加密器，拒绝明文写入同步项');
    }
    await _database
        .into(_database.syncOperations)
        .insert(
          SyncOperationsCompanion.insert(
            userId: Value(_userId ?? ''),
            type: type,
            payload: await _serializePayload(type, data),
            createdAt: DateTime.now(),
          ),
        );
  }

  static Future<void> _deletePendingCreateOperation({
    required String type,
    required String localId,
  }) async {
    final operations = await _pendingCreateOperations(type);
    for (final operation in operations) {
      final payload = await _decodePayload(operation);
      if (payload?['localId'] != localId) {
        continue;
      }
      await (_database.delete(_database.syncOperations)
        ..where((table) => table.id.equals(operation.id))).go();
    }
  }

  static Future<void> _updatePendingCreatePayload({
    required String type,
    required String localId,
    required void Function(Map<String, dynamic> payload) update,
  }) async {
    final operations = await _pendingCreateOperations(type);
    for (final operation in operations) {
      final payload = await _decodePayload(operation);
      if (payload == null || payload['localId'] != localId) {
        continue;
      }
      update(payload);
      await (_database.update(_database.syncOperations)
        ..where((table) => table.id.equals(operation.id))).write(
        SyncOperationsCompanion(
          payload: Value(await _serializePayload(type, payload)),
        ),
      );
    }
  }

  static Future<List<SyncOperation>> _pendingCreateOperations(String type) {
    return (_database.select(_database.syncOperations)..where(
      (table) =>
          table.type.equals(type) &
          table.status.isIn(const ['pending', 'failed']) &
          _ownedByCurrentUser(table.userId),
    )).get();
  }

  /// 派发前重读一次队列行：创建回包可能已把后续操作的 localId 改写成服务端 ID。
  ///
  /// 必须带账号条件：`_userId` 是静态可变值，刷写途中退出登录或换号时，
  /// 只按 id 重读会把上一个账号的行读进当前账号的上下文并回写其本地缓存。
  static Future<SyncOperation?> _reloadPendingOperation(int id) async {
    final rows =
        await (_database.select(_database.syncOperations)..where(
          (table) => table.id.equals(id) & _ownedByCurrentUser(table.userId),
        )).get();
    if (rows.isEmpty || rows.first.status != 'pending') {
      return null;
    }
    return rows.first;
  }

  /// 按类型取出待重放的 reader 操作，按入队时间升序。
  static Future<List<SyncOperation>> _pendingReaderOps({
    required List<String> types,
    int? limit,
  }) async {
    final query =
        (_database.select(_database.syncOperations)
          ..where(
            (table) =>
                table.status.equals('pending') &
                table.type.isIn(types) &
                _ownedByCurrentUser(table.userId),
          )
          ..orderBy([(table) => OrderingTerm.asc(table.createdAt)]));
    if (limit != null) {
      query.limit(limit);
    }
    return query.get();
  }

  /// 清除同书（以及载荷已损坏）的未同步进度行。
  /// 删除同书里记录时刻不晚于本次的待传/失败进度行。
  ///
  /// 返回 true 表示队列里存在记录时刻更晚的一行，本次入队应当作废。
  /// 缺记录时刻的行按最旧处理；本次也没有时刻时退化为原样合并（无从比较）。
  static Future<bool> _supersedePendingProgress(
    String itemId, {
    DateTime? reportedAt,
  }) async {
    final operations =
        await (_database.select(_database.syncOperations)..where(
          (table) =>
              table.type.equals(opProgress) &
              table.status.isIn(const ['pending', 'failed']) &
              _ownedByCurrentUser(table.userId),
        )).get();
    final staleIds = <int>[];
    var hasNewerRow = false;
    for (final operation in operations) {
      final payload = await _decodePayload(operation);
      if (payload == null) {
        // 另一个标签页持有不同会话密钥时本页解不开它的行：这不是"同书旧进度"，
        // 无权删除，跳过即可。删除会让那个标签页的未同步位置永久丢失。
        continue;
      }
      if (payload['itemId'] != itemId) {
        continue;
      }
      final storedAt = DateTime.tryParse(
        payload['clientUpdatedAt'] as String? ?? '',
      );
      if (storedAt == null) {
        staleIds.add(operation.id);
        continue;
      }
      // 本次没有记录时刻时无从比较：队列里带时刻的行更可能是别处刚记的位置，
      // 删掉它就是把已知进度丢掉。在线直传成功后的清理同理，那条进度已经
      // 落库，不需要靠删队列行来合并。
      if (reportedAt == null || storedAt.isAfter(reportedAt)) {
        hasNewerRow = true;
        continue;
      }
      staleIds.add(operation.id);
    }
    await _deleteOwnedOperations(staleIds);
    return hasNewerRow;
  }

  /// 在线直传成功后清理同书已不需要的离线进度行。
  ///
  /// 直传绕过了队列，队列里同书的旧进度必须一并作废，否则下一轮 flush 会把
  /// 更旧的位置再发一次；带更新记录时刻的行由围栏拒绝，这里同样不删。
  static Future<void> clearSupersededProgress(
    String itemId, {
    DateTime? reportedAt,
  }) async {
    await _supersedePendingProgress(itemId, reportedAt: reportedAt);
  }

  // ── 待同步删改查询 ──

  /// 队列中尚未同步成功的删改目标，供远端拉取合并时兜底。
  ///
  /// 离线期间删掉的记录会随远端快照回来，离线改过的内容会被旧值覆盖，
  /// 合并前必须先读这里：待删 ID 直接过滤掉，待改 ID 保留本地字段。
  static Future<ReaderPendingMutations> pendingMutations({
    String? updateType,
    required String deleteType,
    required String idField,
  }) async {
    final types = <String>[if (updateType != null) updateType, deleteType];
    final operations =
        await (_database.select(_database.syncOperations)
              ..where(
                (table) =>
                    table.type.isIn(types) &
                    table.status.isIn(const ['pending', 'failed']) &
                    _ownedByCurrentUser(table.userId),
              )
              // 合并是「后写覆盖先写」：SQLite 不保证按插入顺序返回，
              // 页复用后早期离线修改可能覆盖最新一次，必须显式定序。
              ..orderBy([
                (table) => OrderingTerm.asc(table.createdAt),
                (table) => OrderingTerm.asc(table.id),
              ]))
            .get();
    final deletingIds = <String>{};
    final updatingPayloads = <String, Map<String, dynamic>>{};
    for (final operation in operations) {
      final payload = await _decodePayload(operation);
      final targetId = payload?[idField] as String?;
      if (targetId == null) {
        continue;
      }
      if (operation.type == deleteType) {
        // 同一目标既待删又待改时删除优先：服务端不该再收到一条更新。
        updatingPayloads.remove(targetId);
        deletingIds.add(targetId);
      } else if (!deletingIds.contains(targetId)) {
        updatingPayloads[targetId] = payload!;
      }
    }
    return (deletingIds: deletingIds, updatingPayloads: updatingPayloads);
  }

  // ── 刷新队列 ──

  /// 批量发送队列中的待同步操作。
  ///
  /// 网络请求超时由 Dio 层负责，避免底层请求仍在执行时提前释放同步锁。
  static Future<void> flush({ReaderApi? api}) => runReaderSyncFlush(api);

  /// 这次失败是否等于"服务端已经没有这条记录"：只有删除操作可以按幂等完成处理。
  ///
  /// 创建/更新遇到同一错误名不能吞——目标不存在意味着要新建的内容丢了。
  static bool _isIdempotentDeleteFailure(
    SyncOperation operation,
    AppException error,
  ) {
    if (!_deleteOperationTypes.contains(operation.type)) {
      return false;
    }
    final errorName = error.details['errorName'] as String?;
    return errorName != null && _alreadyGoneErrorNames.contains(errorName);
  }

  /// 根据操作类型分发到对应的 API 调用。
  static Future<void> _dispatch(ReaderApi api, SyncOperation op) async {
    final payload = await _decodePayload(op);
    if (payload == null) {
      // 载荷损坏或无法解密：不写远端，交由刷新循环按不可恢复项收敛。
      throw const _UnrecoverableSyncPayload();
    }

    switch (op.type) {
      case opProgress:
        await api.updateProgress(
          itemId: payload['itemId'] as String,
          charOffset: payload['charOffset'] as int,
          progressPercent: (payload['progressPercent'] as num).toDouble(),
          readingMode: payload['readingMode'] as String? ?? 'scroll',
          chapterId: payload['chapterId'] as String?,
          pageId: payload['pageId'] as String?,
          pageIndex: payload['pageIndex'] as int?,
          pageFingerprint: payload['pageFingerprint'] as String?,
          sourceId: payload['sourceId'] as String?,
          sourcePageIndex: payload['sourcePageIndex'] as int?,
          catalogKey: payload['catalogKey'] as String?,
          manifestVersion: payload['manifestVersion'] as int?,
          intraPageOffset: (payload['intraPageOffset'] as num?)?.toDouble(),
          // 补传沿用入队时的记录时刻，围栏才有意义；缺失时交给服务端按接收时间处理。
          clientUpdatedAt: DateTime.tryParse(
            payload['clientUpdatedAt'] as String? ?? '',
          ),
        );

      case opBookmarkCreate:
        final bookmark = await api.createBookmark(
          itemId: payload['itemId'] as String,
          chapterId: payload['chapterId'] as String?,
          charOffset: payload['charOffset'] as int,
          progressPercent: (payload['progressPercent'] as num).toDouble(),
          note: payload['note'] as String?,
          clientOperationId: payload['localId'] as String?,
        );
        await ReaderSyncReplacements.replaceBookmark(
          payload['localId'] as String?,
          bookmark,
        );

      case opBookmarkDelete:
        await api.deleteBookmark(payload['bookmarkId'] as String);

      case opAnnotationCreate:
        final annotation = await api.createAnnotation(
          itemId: payload['itemId'] as String,
          chapterId: payload['chapterId'] as String?,
          startOffset: payload['startOffset'] as int,
          endOffset: payload['endOffset'] as int,
          highlightText: payload['highlightText'] as String?,
          note: payload['note'] as String?,
          color: payload['color'] as String? ?? '#FFEB3B',
          style: payload['style'] as String?,
          clientOperationId: payload['localId'] as String?,
        );
        await ReaderSyncReplacements.replaceAnnotation(
          payload['localId'] as String?,
          annotation,
        );

      case opAnnotationUpdate:
        await ReaderSyncVersions.dispatchAnnotationUpdate(api, payload);

      case opAnnotationDelete:
        await api.deleteAnnotation(payload['annotationId'] as String);

      case opNoteCreate:
        final note = await api.createNote(
          itemId: payload['itemId'] as String,
          charOffset: payload['charOffset'] as int?,
          title: payload['title'] as String?,
          content: payload['content'] as String,
          clientOperationId: payload['localId'] as String?,
        );
        await ReaderSyncReplacements.replaceNote(
          payload['localId'] as String?,
          note,
        );

      case opNoteUpdate:
        await ReaderSyncVersions.dispatchNoteUpdate(api, payload);

      case opNoteDelete:
        await api.deleteNote(payload['noteId'] as String);

      case opSessionCreate:
        await api.recordSession(
          clientSessionId: payload['clientSessionId'] as String,
          itemId: payload['itemId'] as String,
          startedAt: payload['startedAt'] as String,
          endedAt: payload['endedAt'] as String,
          durationSeconds: payload['durationSeconds'] as int,
        );

      default:
        // 未知操作类型，标记完成避免阻塞队列
        break;
    }
  }

  /// 判断异常是否属于瞬时网络/服务端不可用故障（应走指数退避而非 90 秒后永久丢弃）。
  static bool _isTransientAppException(AppException error) {
    final code = error.code.toUpperCase();
    if (code == AppErrorCodes.networkError ||
        code == AppErrorCodes.networkTimeout ||
        code == 'RATE_LIMITED' ||
        code == 'DEPENDENCY_UNAVAILABLE' ||
        code == 'SERVICE_UNAVAILABLE' ||
        code == 'INTERNAL_ERROR' ||
        code == 'SERVER_ERROR' ||
        code == '408' ||
        code == '429' ||
        code.startsWith('5')) {
      return true;
    }
    final statusCode = error.details['statusCode'];
    if (statusCode is int) {
      return statusCode == 408 || statusCode == 429 || statusCode >= 500;
    }
    return false;
  }

  /// 计算第 [attempt] 次（1-indexed）瞬时失败后的指数退避间隔：30s -> 60s -> 120s -> ... -> 上限 15m。
  static Duration _backoffDurationFor(int attempt) {
    final shift = (attempt - 1).clamp(0, 5);
    final seconds = (30 * (1 << shift)).clamp(30, 900);
    return Duration(seconds: seconds);
  }

  /// 将可重试失败项重新放回待同步状态。
  ///
  /// [respectBackoff] 为 true 时（由后台定时重放传入），瞬时网络/服务故障遵循指数退避窗口，
  /// 避免 30s 周期定时器在 90s 服务重启期间耗尽重试次数并丢弃进度或卡死笔记；
  /// [maxRetries] 控制瞬时项重试上限（非瞬时/损坏载荷始终受 [maxOperationRetries] 约束）。
  static Future<void> retryFailed({
    int maxRetries = maxOperationRetries,
    bool respectBackoff = false,
    DateTime? now,
  }) async {
    final currentTime = now ?? DateTime.now();
    final failedRows =
        await (_database.select(_database.syncOperations)..where(
          (table) =>
              table.status.equals('failed') &
              table.type.isIn(_readerOperationTypes) &
              _ownedByCurrentUser(table.userId),
        )).get();
    final eligibleIds = <int>[];
    for (final row in failedRows) {
      final isTransient = _transientFailedOpIds.contains(row.id);
      final limit =
          isTransient
              ? maxRetries
              : (maxRetries < maxOperationRetries
                  ? maxRetries
                  : maxOperationRetries);
      if (row.retryCount >= limit) {
        continue;
      }
      if (isTransient && respectBackoff) {
        final nextRetryAt = _nextRetryAtByOpId[row.id];
        if (nextRetryAt != null && currentTime.isBefore(nextRetryAt)) {
          continue;
        }
      }
      eligibleIds.add(row.id);
    }
    if (eligibleIds.isEmpty) {
      return;
    }
    await (_database.update(_database.syncOperations)..where(
      (table) => table.id.isIn(eligibleIds),
    )).write(const SyncOperationsCompanion(status: Value('pending')));
  }

  /// 当前账号处于失败态的阅读同步项数量（供连接监听器上报用户可见提示）。
  static Future<int> failedCount() async {
    if (_db == null) {
      return 0;
    }
    final count = _database.syncOperations.id.count();
    final query =
        _database.selectOnly(_database.syncOperations)
          ..addColumns([count])
          ..where(
            _database.syncOperations.status.equals('failed') &
                _database.syncOperations.type.isIn(_readerOperationTypes) &
                _ownedByCurrentUser(_database.syncOperations.userId),
          );
    final result = await query.getSingle();
    return result.read(count) ?? 0;
  }

  /// 队列中待处理的同步项数量。
  static Future<int> pendingCount() async {
    final count = _database.syncOperations.id.count();
    final query =
        _database.selectOnly(_database.syncOperations)
          ..addColumns([count])
          ..where(
            _database.syncOperations.status.equals('pending') &
                _database.syncOperations.type.isIn(_readerOperationTypes) &
                _ownedByCurrentUser(_database.syncOperations.userId),
          );
    final result = await query.getSingle();
    return result.read(count) ?? 0;
  }

  static Future<void> _markCompleted(int id) {
    _transientFailedOpIds.remove(id);
    _nextRetryAtByOpId.remove(id);
    return (_database.update(_database.syncOperations)
      ..where((table) => table.id.equals(id))).write(
      SyncOperationsCompanion(
        status: const Value('completed'),
        syncedAt: Value(DateTime.now()),
      ),
    );
  }

  static Future<void> _markFailed(
    SyncOperation operation, {
    bool transient = false,
  }) {
    final nextRetryCount = operation.retryCount + 1;
    if (transient) {
      _transientFailedOpIds.add(operation.id);
      _nextRetryAtByOpId[operation.id] = DateTime.now().add(
        _backoffDurationFor(nextRetryCount),
      );
    } else {
      _transientFailedOpIds.remove(operation.id);
      _nextRetryAtByOpId.remove(operation.id);
    }
    return (_database.update(_database.syncOperations)
      ..where((table) => table.id.equals(operation.id))).write(
      SyncOperationsCompanion(
        status: const Value('failed'),
        retryCount: Value(nextRetryCount),
      ),
    );
  }
}

/// 队列中尚未同步成功的删改目标。
typedef ReaderPendingMutations =
    ({
      Set<String> deletingIds,
      Map<String, Map<String, dynamic>> updatingPayloads,
    });

/// 创建回包的 ID 归位：把客户端临时 ID 改写成服务端真实 ID。
///
/// 从 [ReaderSyncQueue] 拆出，职责是「一次创建成功后需要对齐的三件事」：
/// 改写指向 localId 的后续操作、替换本地行、以及本地行已被删时补发清理。
/// 与队列本体的差别在于它只处理创建回包，不参与入队与刷写调度。
class ReaderSyncReplacements {
  /// 创建请求在途期间用户可能已经删除或改写了这条本地记录：回包后既不能把已删的
  /// 记录写回本地（服务端刚创建的那份也得跟着清），也不能让服务端返回值覆盖用户
  /// 刚写的内容（那才是最新意图，需要补一条更新把服务端对齐过来）。
  static ReaderLocalStorage get _localStorage => ReaderLocalStorage(
    ReaderSyncQueue._database,
    textCipher: ReaderSyncQueue._textCipher,
    userId: ReaderSyncQueue._userId,
  );

  static Future<void> replaceBookmark(
    String? localId,
    ReaderBookmark bookmark,
  ) async {
    if (localId == null || localId.isEmpty || localId == bookmark.id) {
      return;
    }
    final rewritten = await _rewritePendingReference(
      localId: localId,
      serverId: bookmark.id,
      types: const {ReaderSyncQueue.opBookmarkDelete},
      field: 'bookmarkId',
    );
    final replaced = await _localStorage.replaceBookmarkId(
      localId: localId,
      serverBookmark: bookmark,
    );
    if (!replaced && !rewritten.contains(ReaderSyncQueue.opBookmarkDelete)) {
      await ReaderSyncQueue.enqueueBookmarkDelete(bookmarkId: bookmark.id);
    }
  }

  static Future<void> replaceAnnotation(
    String? localId,
    ReaderAnnotation annotation,
  ) async {
    if (localId == null || localId.isEmpty || localId == annotation.id) {
      return;
    }
    // 创建在途期间用户已排队的更新/删除仍指向 localId；服务端真 ID 回来后
    // 必须先改写这些操作，否则它们会带着临时 ID 必定失败。
    final rewritten = await _rewritePendingReference(
      localId: localId,
      serverId: annotation.id,
      types: const {
        ReaderSyncQueue.opAnnotationUpdate,
        ReaderSyncQueue.opAnnotationDelete,
      },
      field: 'annotationId',
    );
    // 旧行由替换事务自己读出：本地行在 HTTP 在途期间被删时返回 null，
    // 此时服务端刚创建的记录要补发删除，也不能再为一条已删记录排更新。
    final local = await _localStorage.replaceAnnotationId(
      localId: localId,
      serverAnnotation: annotation,
    );
    if (local == null) {
      if (!rewritten.contains(ReaderSyncQueue.opAnnotationDelete)) {
        await ReaderSyncQueue.enqueueAnnotationDelete(
          annotationId: annotation.id,
        );
      }
      return;
    }
    final note = local.note;
    final color = local.color;
    final style = local.style;
    if (note != annotation.note ||
        color != annotation.color ||
        style != annotation.style) {
      await ReaderSyncQueue.enqueueAnnotationUpdate(
        annotationId: annotation.id,
        note: note,
        color: color,
        style: style != annotation.style ? style : null,
      );
    }
  }

  static Future<void> replaceNote(String? localId, ReaderNote note) async {
    if (localId == null || localId.isEmpty || localId == note.id) {
      return;
    }
    final rewritten = await _rewritePendingReference(
      localId: localId,
      serverId: note.id,
      types: const {ReaderSyncQueue.opNoteUpdate, ReaderSyncQueue.opNoteDelete},
      field: 'noteId',
    );
    final local = await _localStorage.replaceNoteId(
      localId: localId,
      serverNote: note,
    );
    if (local == null) {
      if (!rewritten.contains(ReaderSyncQueue.opNoteDelete)) {
        await ReaderSyncQueue.enqueueNoteDelete(noteId: note.id);
      }
      return;
    }
    if (local.title != note.title || local.content != note.content) {
      await ReaderSyncQueue.enqueueNoteUpdate(
        noteId: note.id,
        title: local.title,
        content: local.content,
      );
    }
  }

  /// 把队列中指向客户端临时 ID 的更新/删除操作改写到服务端真实 ID。
  ///
  /// 只处理当前账号的 pending/failed 行；已完成行会在 flush 末尾清理。
  static Future<Set<String>> _rewritePendingReference({
    required String localId,
    required String serverId,
    required Set<String> types,
    required String field,
  }) async {
    final database = ReaderSyncQueue._database;
    final operations =
        await (database.select(database.syncOperations)..where(
          (table) =>
              table.type.isIn(types) &
              table.status.isIn(const ['pending', 'failed']) &
              ReaderSyncQueue._ownedByCurrentUser(table.userId),
        )).get();
    final rewritten = <String>{};
    for (final operation in operations) {
      final payload = await _decodePayload(operation);
      if (payload == null || payload[field] != localId) {
        continue;
      }
      payload[field] = serverId;
      await (database.update(database.syncOperations)
        ..where((table) => table.id.equals(operation.id))).write(
        SyncOperationsCompanion(
          payload: Value(await _serializePayload(operation.type, payload)),
        ),
      );
      rewritten.add(operation.type);
    }
    return rewritten;
  }
}

/// 更新请求的乐观锁版本：读本地最后看到的版本、成功后回写、冲突时取回远端版本。
///
/// 从 [ReaderSyncQueue] 拆出，只服务「更新已有记录」这一条链路：创建走
/// `ReaderSyncReplacements`，进度与书签不需要版本。冲突重试仍是本地内容覆盖，
/// 只是让它在覆盖前经过一次显式确认，避免并发编辑完全无感地互相抹掉。
class ReaderSyncVersions {
  /// 更新批注：带上本地最后看到的版本；被其他设备改过时取回新版本重试一次。
  static Future<void> dispatchAnnotationUpdate(
    ReaderApi api,
    Map<String, dynamic> payload,
  ) async {
    final annotationId = payload['annotationId'] as String;
    final note = payload['note'] as String?;
    final color = payload['color'] as String?;
    final style = payload['style'] as String?;
    try {
      await _applyAnnotationUpdate(
        api,
        annotationId,
        note: note,
        color: color,
        style: style,
      );
    } on AppException catch (error) {
      if (error.code != AppErrorCodes.conflict) rethrow;
      if (!await rebaseAnnotation(api, annotationId)) {
        // 服务端已没有这条批注：本地无从对齐版本，留给失败队列显式暴露。
        rethrow;
      }
      await _applyAnnotationUpdate(
        api,
        annotationId,
        note: note,
        color: color,
        style: style,
      );
    }
  }

  static Future<void> dispatchNoteUpdate(
    ReaderApi api,
    Map<String, dynamic> payload,
  ) async {
    final noteId = payload['noteId'] as String;
    final title = payload['title'] as String?;
    final content = payload['content'] as String;
    try {
      await _applyNoteUpdate(api, noteId, title: title, content: content);
    } on AppException catch (error) {
      if (error.code != AppErrorCodes.conflict) rethrow;
      if (!await rebaseNote(api, noteId)) {
        rethrow;
      }
      await _applyNoteUpdate(api, noteId, title: title, content: content);
    }
  }

  static Future<void> _applyAnnotationUpdate(
    ReaderApi api,
    String annotationId, {
    String? note,
    String? color,
    String? style,
  }) async {
    final updated = await api.updateAnnotation(
      annotationId,
      note: note,
      color: color,
      style: style,
      expectedVersion: await localAnnotationVersion(annotationId),
    );
    await writeAnnotationVersion(annotationId, updated.version);
  }

  static Future<void> _applyNoteUpdate(
    ReaderApi api,
    String noteId, {
    String? title,
    required String content,
  }) async {
    final updated = await api.updateNote(
      noteId,
      title: title,
      content: content,
      expectedVersion: await localNoteVersion(noteId),
    );
    await writeNoteVersion(noteId, updated.version);
  }

  static Future<int?> localAnnotationVersion(String annotationId) async {
    final db = ReaderSyncQueue._db;
    if (db == null) return null;
    final row =
        await (db.select(db.cachedReaderAnnotations)..where(
          (t) =>
              t.id.equals(annotationId) &
              ReaderSyncQueue._ownedByCurrentUser(t.userId),
        )).getSingleOrNull();
    return row?.version;
  }

  static Future<void> writeAnnotationVersion(
    String annotationId,
    int? version,
  ) async {
    final db = ReaderSyncQueue._db;
    if (db == null || version == null) return;
    await (db.update(db.cachedReaderAnnotations)..where(
      (t) =>
          t.id.equals(annotationId) &
          ReaderSyncQueue._ownedByCurrentUser(t.userId),
    )).write(CachedReaderAnnotationsCompanion(version: Value(version)));
  }

  /// 冲突后取回服务端当前版本写入本地，供下一次（也是最后一次）重试携带。
  static Future<bool> rebaseAnnotation(
    ReaderApi api,
    String annotationId,
  ) async {
    final db = ReaderSyncQueue._db;
    if (db == null) return false;
    final row =
        await (db.select(db.cachedReaderAnnotations)..where(
          (t) =>
              t.id.equals(annotationId) &
              ReaderSyncQueue._ownedByCurrentUser(t.userId),
        )).getSingleOrNull();
    if (row == null) return false;
    final remote = await api.annotations(row.readerItemId);
    for (final annotation in remote) {
      if (annotation.id == annotationId) {
        await writeAnnotationVersion(annotationId, annotation.version);
        return annotation.version != null;
      }
    }
    return false;
  }

  static Future<int?> localNoteVersion(String noteId) async {
    final db = ReaderSyncQueue._db;
    if (db == null) return null;
    final row =
        await (db.select(db.cachedReaderNotes)..where(
          (t) =>
              t.id.equals(noteId) &
              ReaderSyncQueue._ownedByCurrentUser(t.userId),
        )).getSingleOrNull();
    return row?.version;
  }

  static Future<void> writeNoteVersion(String noteId, int? version) async {
    final db = ReaderSyncQueue._db;
    if (db == null || version == null) return;
    await (db.update(db.cachedReaderNotes)..where(
      (t) =>
          t.id.equals(noteId) & ReaderSyncQueue._ownedByCurrentUser(t.userId),
    )).write(CachedReaderNotesCompanion(version: Value(version)));
  }

  static Future<bool> rebaseNote(ReaderApi api, String noteId) async {
    final db = ReaderSyncQueue._db;
    if (db == null) return false;
    final row =
        await (db.select(db.cachedReaderNotes)..where(
          (t) =>
              t.id.equals(noteId) &
              ReaderSyncQueue._ownedByCurrentUser(t.userId),
        )).getSingleOrNull();
    if (row == null) return false;
    final remote = await api.notes(row.readerItemId);
    for (final note in remote) {
      if (note.id == noteId) {
        await writeNoteVersion(noteId, note.version);
        return note.version != null;
      }
    }
    return false;
  }
}
