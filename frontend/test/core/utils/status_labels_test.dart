import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations_en.dart';
import 'package:omninest/app/l10n/app_localizations_zh.dart';
import 'package:omninest/core/utils/status_labels.dart';

void main() {
  final zh = AppLocalizationsZh();
  final en = AppLocalizationsEn();

  group('providerTypeLabel', () {
    test('将新枚举 OBJECT_STORAGE 与历史枚举 MINIO 均映射为对象存储标签', () {
      expect(
        providerTypeLabel(zh, 'OBJECT_STORAGE'),
        zh.statusProviderObjectStorage,
      );
      expect(providerTypeLabel(zh, 'MINIO'), zh.statusProviderObjectStorage);
      expect(
        providerTypeLabel(zh, 'object_storage'),
        zh.statusProviderObjectStorage,
      );
      expect(providerTypeLabel(zh, 'minio'), zh.statusProviderObjectStorage);

      expect(
        providerTypeLabel(en, 'OBJECT_STORAGE'),
        en.statusProviderObjectStorage,
      );
      expect(providerTypeLabel(en, 'MINIO'), en.statusProviderObjectStorage);
    });

    test('覆盖其余存储类型并原样透传未知枚举值', () {
      expect(
        providerTypeLabel(zh, 'LOCAL_FILESYSTEM'),
        zh.statusProviderLocalFilesystem,
      );
      expect(providerTypeLabel(zh, 'S3_EXTERNAL'), zh.statusProviderS3External);
      expect(
        providerTypeLabel(zh, 'RCLONE_EXTERNAL'),
        zh.statusProviderRcloneExternal,
      );
      expect(providerTypeLabel(zh, 'FUTURE_PROVIDER'), 'FUTURE_PROVIDER');
    });
  });

  test('其余状态标签映射保留未知值透传语义', () {
    expect(healthStatusLabel(zh, 'HEALTHY'), zh.statusHealthHealthy);
    expect(healthStatusLabel(zh, 'UNKNOWN_STATE'), 'UNKNOWN_STATE');
    expect(scopeTypeLabel(en, 'SHARED'), en.statusScopeShared);
    expect(managementModeLabel(en, 'MANAGED'), en.statusManagementManaged);
    expect(storageSourceKindLabel(zh, null), zh.videoSourceManaged);
  });
}
