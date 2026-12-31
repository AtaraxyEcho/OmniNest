import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/core/storage/local_database.dart';

/// 验证 LocalDatabase.onUpgrade 对已存在列的幂等容错：
/// 历史版本中断或重复回放迁移（from < 8 / 10 / 11）不得因 duplicate column name 崩溃。
void main() {
  for (final legacyVersion in const [7, 9, 10]) {
    test('从 schema v$legacyVersion 重放升级到最新版对已有列保持幂等', () async {
      final temporaryDirectory = await Directory.systemTemp.createTemp(
        'local-db-upgrade-v$legacyVersion-',
      );
      final databaseFile = File(
        '${temporaryDirectory.path}${Platform.pathSeparator}legacy.sqlite',
      );
      addTearDown(() async {
        if (await temporaryDirectory.exists()) {
          await temporaryDirectory.delete(recursive: true);
        }
      });

      // 先按当前 schema 建全表（已含全部新增列），再把 user_version 回退到旧版本号，
      // 模拟半升级后重开数据库重放 onUpgrade 的真实故障场景。
      final seeded = LocalDatabase(NativeDatabase(databaseFile));
      await seeded.customSelect('select 1').get();
      await seeded.customStatement('PRAGMA user_version = $legacyVersion');
      await seeded.close();

      final upgraded = LocalDatabase(NativeDatabase(databaseFile));
      addTearDown(upgraded.close);

      final result =
          await upgraded.customSelect('PRAGMA user_version').getSingle();
      expect(result.read<int>('user_version'), upgraded.schemaVersion);
    });
  }
}
