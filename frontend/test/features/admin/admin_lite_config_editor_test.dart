import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/features/admin/application/admin_operations_controller.dart';
import 'package:omninest/features/admin/data/admin_operations_api.dart';
import 'package:omninest/features/admin/domain/admin_operations.dart';
import 'package:omninest/features/admin/presentation/pages/admin_mobile_lite_page.dart';

class _RecordingAdminOperationsApi extends Fake implements AdminOperationsApi {
  final List<(String key, String value)> updates = <(String, String)>[];
  int systemLogPageCalls = 0;

  @override
  Future<AdminConfigEntry> updateConfig(
    String key,
    String value, [
    String? reason,
  ]) async {
    updates.add((key, value));
    return AdminConfigEntry(
      key: key,
      value: value,
      valueType: 'NUMBER',
      category: 'storage',
      refreshScope: 'HOT',
      updatedAt: '2026-12-31T00:00:00Z',
    );
  }

  @override
  Future<AdminSystemLogPage> systemLogPage({
    int page = 0,
    int size = 100,
    String level = 'ALL',
    String source = 'ALL',
    String query = '',
    CancelToken? cancelToken,
  }) async {
    systemLogPageCalls++;
    return AdminSystemLogPage(
      items: List<AdminSystemLogItem>.generate(
        size,
        (i) => AdminSystemLogItem(
          id: 'log-$page-$i',
          timestamp: '2026-12-31T00:00:00Z',
          level: 'INFO',
          source: 'API',
          message: 'msg-$page-$i',
        ),
      ),
      page: page,
      size: size,
      totalElements: 500,
      totalPages: 5,
      levelCounts: const <String, int>{'INFO': 500},
      sources: const <String>['API'],
    );
  }
}

void main() {
  testWidgets('轻量管理台配置编辑弹窗拦截非法数字，并正确换算字节单位保存', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeApi = _RecordingAdminOperationsApi();
    const configView = AdminConfigManagementView(
      items: <AdminConfigEntry>[
        AdminConfigEntry(
          key: 'storage.default_quota_bytes',
          value: '1073741824',
          valueType: 'NUMBER',
          category: 'storage',
          refreshScope: 'HOT',
          updatedAt: '2026-12-31T00:00:00Z',
          editable: true,
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminOperationsApiProvider.overrideWithValue(fakeApi),
          adminConfigsProvider.overrideWith((ref) async => configView),
        ],
        child: MaterialApp(
          theme: OmniNestTheme.dark(),
          locale: const Locale('en'),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const AdminMobileLitePage(initialSectionSegment: 'config'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 点击配置条目打开编辑弹窗（显示 1 GB）。
    await tester.tap(find.text('storage.default_quota_bytes'));
    await tester.pumpAndSettle();

    expect(find.text('GB'), findsOneWidget);

    // 输入非法数字并点保存，必须留在弹窗并展示校验错误，不能调用 updateConfig。
    final field = find.byType(TextField).last;
    await tester.enterText(field, 'not-a-number');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid number'), findsOneWidget);
    expect(fakeApi.updates, isEmpty);

    // 改为合法数字 2（GB）后保存，应换算为 2 * 1024^3 字节提交。
    await tester.enterText(field, '2');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(
      fakeApi.updates,
      equals([('storage.default_quota_bytes', '2147483648')]),
    );
  });

  test('系统日志导出在 CancelToken 已取消时立即中止分页抓取', () async {
    final fakeApi = _RecordingAdminOperationsApi();
    final container = ProviderContainer(
      overrides: [adminOperationsApiProvider.overrideWithValue(fakeApi)],
    );
    addTearDown(container.dispose);

    final cancelToken = CancelToken()..cancel('user aborted');
    final items = await container
        .read(adminOperationsActionsProvider)
        .exportSystemLogs(
          level: 'ALL',
          source: 'ALL',
          query: '',
          cancelToken: cancelToken,
        );

    expect(items, isEmpty);
    expect(fakeApi.systemLogPageCalls, equals(0));
  });
}
