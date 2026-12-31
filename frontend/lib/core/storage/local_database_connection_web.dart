import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';
import 'package:web/web.dart' as web;

/// 打开 Web 平台 SQLite 数据库连接。
QueryExecutor openConnection() {
  return DatabaseConnection.delayed(
    Future(() async {
      // 必须基于 document.baseURI 解析，防止子路径部署（--base-href=/omninest/）无尾斜杠时退回根路径 404。
      final baseUri = Uri.tryParse(web.document.baseURI) ?? Uri.base;
      final result = await WasmDatabase.open(
        databaseName: 'omninest_cache',
        sqlite3Uri: baseUri.resolve('sqlite3.wasm'),
        driftWorkerUri: baseUri.resolve('drift_worker.js'),
      );
      return result.resolvedExecutor;
    }),
  );
}
