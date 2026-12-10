// 托管态分享面板：原型眉标 + 环境开关行 + 分段 + 酸绿主行动，
// 创建失败必须在面板内给出本地化摘要而不是停在忙碌态。
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/workstation_controls.dart';
import 'package:omninest/features/files/data/file_providers.dart';
import 'package:omninest/features/files/domain/file_manager_models.dart';
import 'package:omninest/features/files/domain/file_node.dart';
import 'package:omninest/features/files/domain/file_repository.dart';
import 'package:omninest/features/files/presentation/widgets/share_link_sheet.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

class _MockFileRepository extends Mock implements FileRepository {}

/// 固定分享基址：避免解析流程触达环境与网络。
class _StubShareBaseUrlResolver implements WebShareBaseUrlResolver {
  const _StubShareBaseUrlResolver();

  @override
  Future<String> resolve() async => 'https://share.test';
}

const _seedFile = FileNode(
  id: 'file-1',
  parentId: null,
  name: 'golden-hour.jpg',
  isFolder: false,
  nodeType: 'FILE',
  normalizedPath: '/Photos/golden-hour.jpg',
  sizeBytes: 2048,
  mimeType: 'image/jpeg',
  updatedAt: null,
);

FileShareLink _link({String? generatedPassword}) {
  return FileShareLink(
    id: 'share-1',
    resourceType: 'FILE',
    resourceId: 'file-1',
    resourceName: _seedFile.name,
    shareCode: 'ab12cd',
    status: 'ACTIVE',
    accessCount: 0,
    createdAt: DateTime(2026, 10, 5),
    generatedPassword: generatedPassword,
  );
}

void _stubCreate(
  FileRepository repository, {
  Object? error,
  FileShareLink? link,
}) {
  when(
    () => repository.createShareLink(
      resourceId: any(named: 'resourceId'),
      resourceType: any(named: 'resourceType'),
      password: any(named: 'password'),
      generatePassword: any(named: 'generatePassword'),
      expiresAt: any(named: 'expiresAt'),
      maxAccessCount: any(named: 'maxAccessCount'),
      allowDownloads: any(named: 'allowDownloads'),
      originalQuality: any(named: 'originalQuality'),
      includeLocation: any(named: 'includeLocation'),
    ),
  ).thenAnswer((_) async {
    if (error != null) {
      throw error;
    }
    return link!;
  });
}

Future<void> _openSheet(
  WidgetTester tester,
  FileRepository repository, {
  FileShareLink? existingShare,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        fileRepositoryProvider.overrideWithValue(repository),
        webShareBaseUrlResolverProvider.overrideWithValue(
          const _StubShareBaseUrlResolver(),
        ),
      ],
      child: MaterialApp(
        theme: OmniNestTheme.dark(),
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
        home: Scaffold(
          body: MobileShellScope(
            hosted: true,
            child: Builder(
              builder:
                  (context) => TextButton(
                    onPressed:
                        () => ShareLinkSheet.show(
                          context,
                          file: _seedFile,
                          existingShare: existingShare,
                        ),
                    child: const Text('打开分享面板'),
                  ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('打开分享面板'));
  await tester.pumpAndSettle();
}

/// 原型 `Files.tsx:260`：未分享文件默认 Off，必须先选一档 Access 才能创建。
Future<void> _selectAccess(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

Future<void> _tapCreate(WidgetTester tester) async {
  await tester.tap(find.text('创建分享链接'));
  await tester.pumpAndSettle();
}

/// 托管面板现在有口令/下载/原图/位置四个原型开关；按行标题取对应的那个，
/// 不能用 `find.byType(MobileEnvSwitch)` 单点，否则多控件 finder 会直接抛错。
Finder _hostedSwitch(String title) => find.descendant(
  of: find.ancestor(of: find.text(title), matching: find.byType(Row)),
  matching: find.byType(MobileEnvSwitch),
);

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async => null,
        );
  });

  testWidgets('托管态用原型分段与开关行，不出现工位控件', (tester) async {
    final repository = _MockFileRepository();
    _stubCreate(repository, link: _link());
    await _openSheet(tester, repository);
    // Access 三档：默认 Off 时策略区收起，选 Anyone 后展开。
    expect(find.text('访问范围'), findsOneWidget);
    expect(find.text('已关闭'), findsOneWidget);
    expect(find.text('任何人可访问'), findsOneWidget);
    expect(find.text('口令访问'), findsOneWidget);
    expect(find.text('过期时间'), findsNothing, reason: 'Off 档不展示策略');
    await _selectAccess(tester, '任何人可访问');

    expect(tester.takeException(), isNull);
    // 有效期是原型 `.segmented` 三档，而不是桌面日期选择器。
    expect(find.text('过期时间'), findsOneWidget);
    expect(find.text('永久有效'), findsOneWidget);
    expect(find.text('7 天'), findsOneWidget);
    expect(find.text('30 天'), findsOneWidget);
    expect(find.text('高级选项'), findsOneWidget);
    expect(find.text('创建分享链接'), findsOneWidget);
    // 工位形态控件不得混入托管面板：分段走 MobileSegmentedControl，
    // 口令开关走原型 .notif-toggle-row。
    expect(
      find.byWidgetPredicate((widget) => widget is MobileSegmentedControl),
      findsAtLeastNWidgets(1),
    );
    // 口令从独立开关收进 Access 三档，只剩媒体/下载三个原型开关。
    expect(find.byType(MobileEnvSwitch), findsNWidgets(3));
    for (final title in const <String>['允许下载', '原始画质', '包含位置信息']) {
      expect(_hostedSwitch(title), findsOneWidget, reason: title);
    }
    expect(
      find.byType(WorkstationToggle),
      findsNothing,
      reason: '托管态口令走 Access 分段，不出现工位开关',
    );
  });

  testWidgets('开启口令后出现提取码分段与自定义口令字段', (tester) async {
    final repository = _MockFileRepository();
    _stubCreate(repository, link: _link());
    await _openSheet(tester, repository);

    await _selectAccess(tester, '口令访问');
    expect(find.text('提取码'), findsOneWidget);
    expect(find.text('随机生成'), findsOneWidget);
    expect(find.text('自定义密码'), findsOneWidget);

    await tester.tap(find.text('自定义密码'));
    await tester.pumpAndSettle();
    final passwordField = find.widgetWithText(TextField, '自定义密码');
    expect(passwordField, findsOneWidget);
    final field = tester.widget<TextField>(passwordField);
    expect(field.obscureText, isTrue, reason: '口令字段保持掩码');
    expect(field.controller?.text, isEmpty, reason: '切到自定义口令不应残留既有输入');
  });

  testWidgets('创建成功后展示链接与提取码', (tester) async {
    final repository = _MockFileRepository();
    _stubCreate(repository, link: _link(generatedPassword: 'XK3F'));
    await _openSheet(tester, repository);
    await _selectAccess(tester, '任何人可访问');

    await _tapCreate(tester);

    expect(tester.takeException(), isNull);
    expect(
      find.textContaining('https://share.test/#/s/ab12cd'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.copy), findsWidgets);
    expect(find.textContaining('密码: XK3F'), findsOneWidget);
  });

  testWidgets('创建失败在面板内给出本地化摘要并可重试', (tester) async {
    final repository = _MockFileRepository();
    _stubCreate(
      repository,
      error: const AppException(
        code: 'SHARE_CREATE_FAILED',
        message: '分享域名未配置',
      ),
    );
    await _openSheet(tester, repository);
    await _selectAccess(tester, '任何人可访问');

    await _tapCreate(tester);

    expect(tester.takeException(), isNull);
    // 摘要行取本地化标签，不得把 AppLocalizations 对象插进文案。
    expect(find.text('创建失败：分享域名未配置'), findsOneWidget);
    expect(find.textContaining('AppLocalizations'), findsNothing);
    // 失败后按钮回到可用态，不卡在忙碌指示上。
    expect(find.text('创建分享链接'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    verify(
      () => repository.createShareLink(
        resourceId: any(named: 'resourceId'),
        resourceType: any(named: 'resourceType'),
        password: any(named: 'password'),
        generatePassword: any(named: 'generatePassword'),
        expiresAt: any(named: 'expiresAt'),
        maxAccessCount: any(named: 'maxAccessCount'),
        allowDownloads: any(named: 'allowDownloads'),
        originalQuality: any(named: 'originalQuality'),
        includeLocation: any(named: 'includeLocation'),
      ),
    ).called(1);
  });

  testWidgets('已建分享就地改设置：只发 PATCH 且不换地址', (tester) async {
    final repository = _MockFileRepository();
    final existing = FileShareLink(
      id: 'share-1',
      resourceType: 'FILE',
      resourceId: 'file-1',
      resourceName: _seedFile.name,
      shareCode: 'ab12cd',
      status: 'ACTIVE',
      accessCount: 3,
      maxAccessCount: 5,
      createdAt: DateTime(2026, 10, 5),
    );
    when(
      () => repository.updateShareLink(
        shareId: any(named: 'shareId'),
        password: any(named: 'password'),
        expiresAt: any(named: 'expiresAt'),
        maxAccessCount: any(named: 'maxAccessCount'),
        allowDownloads: any(named: 'allowDownloads'),
        originalQuality: any(named: 'originalQuality'),
        includeLocation: any(named: 'includeLocation'),
      ),
    ).thenAnswer(
      (_) async => FileShareLink(
        id: 'share-1',
        resourceType: 'FILE',
        resourceId: 'file-1',
        resourceName: _seedFile.name,
        shareCode: 'ab12cd',
        status: 'ACTIVE',
        accessCount: 3,
        maxAccessCount: 8,
        createdAt: DateTime(2026, 10, 5),
      ),
    );

    await _openSheet(tester, repository, existingShare: existing);

    expect(find.text('分享设置'), findsOneWidget);
    // 表单按分享现值预填，改哪一项就只发那一项。
    await tester.enterText(find.widgetWithText(TextField, '最大访问次数'), '8');
    await tester.tap(find.text('保存设置'));
    await tester.pumpAndSettle();

    // 次数上限取界面值；有效期原本为空且未改动，下发空串即"长期有效"；
    // 密码框留空必须是"不修改"，不能被当成清除密码。
    verify(
      () => repository.updateShareLink(
        shareId: 'share-1',
        password: null,
        expiresAt: '',
        maxAccessCount: 8,
        allowDownloads: true,
        originalQuality: true,
        includeLocation: true,
      ),
    ).called(1);
    verifyNever(
      () => repository.createShareLink(
        resourceId: any(named: 'resourceId'),
        resourceType: any(named: 'resourceType'),
        password: any(named: 'password'),
        generatePassword: any(named: 'generatePassword'),
        expiresAt: any(named: 'expiresAt'),
        maxAccessCount: any(named: 'maxAccessCount'),
        allowDownloads: any(named: 'allowDownloads'),
        originalQuality: any(named: 'originalQuality'),
        includeLocation: any(named: 'includeLocation'),
      ),
    );
    // 地址仍然可复制：编辑设置不得让已发出的链接失效。
    expect(find.text('https://share.test/#/s/ab12cd'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // 成功提示是自消失 toast，测试结束前要把它的定时器跑完。
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });
}
