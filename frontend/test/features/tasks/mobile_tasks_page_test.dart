import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/application/media_import_queue_controller.dart';
import 'package:omninest/features/tasks/application/task_controller.dart';
import 'package:omninest/features/tasks/data/task_api.dart';
import 'package:omninest/features/tasks/domain/task_record.dart';
import 'package:omninest/features/tasks/presentation/pages/tasks_page.dart';

void main() {
  testWidgets('任务中心加载后端任务并打开明细面板', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = _MockTaskApi();
    when(() => api.list(page: 0)).thenAnswer(
      (_) async => [
        TaskRecord(
          id: 'task-1',
          taskType: 'TRANSCODE',
          status: 'FAILED',
          errorMessage: 'network.timeout',
          retryCount: 0,
          maxRetries: 3,
          createdAt: DateTime(2026, 11, 29),
        ),
      ],
    );
    when(() => api.summary()).thenAnswer(
      (_) async => const ActiveTaskSummary(activeCount: 0, failedCount: 1),
    );
    when(() => api.retry('task-1')).thenAnswer((_) async {});
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          taskApiProvider.overrideWithValue(api),
          userCapabilitiesProvider.overrideWithValue(_taskCapabilities),
          fileBrowserControllerProvider.overrideWith(_EmptyFiles.new),
        ],
        child: MaterialApp(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          theme: OmniNestTheme.dark(),
          home: const MobileShellScope(hosted: true, child: MobileTasksPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('失败').first);
    await tester.pumpAndSettle();
    // 未映射的裸 taskType 由 _humanizeTaskTitle 兜底显示为「后台任务」，详情面板展示原始 taskId。
    expect(find.text('后台任务'), findsAtLeastNWidgets(1));
    expect(find.text('上传队列'), findsNothing);
    await tester.tap(find.text('后台任务').first);
    await tester.pumpAndSettle();
    expect(find.text('任务详情'), findsOneWidget);
    expect(find.text('task-1'), findsOneWidget);
    Navigator.of(tester.element(find.text('任务详情'))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('重试'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    verify(() => api.retry('task-1')).called(1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('排队与重试等待任务计入权威运行摘要', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = _MockTaskApi();
    when(() => api.list(page: 0)).thenAnswer(
      (_) async => [
        TaskRecord(
          id: 'pending-1',
          taskType: 'SCAN',
          status: 'QUEUED',
          retryCount: 0,
          maxRetries: 3,
          createdAt: DateTime(2026, 11, 29),
        ),
        TaskRecord(
          id: 'retry-1',
          taskType: 'TRANSCODE',
          status: 'RETRY_WAIT',
          retryCount: 1,
          maxRetries: 3,
          createdAt: DateTime(2026, 11, 29),
        ),
      ],
    );
    when(() => api.summary()).thenAnswer(
      (_) async => const ActiveTaskSummary(activeCount: 2, failedCount: 0),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          taskApiProvider.overrideWithValue(api),
          userCapabilitiesProvider.overrideWithValue(_taskCapabilities),
          fileBrowserControllerProvider.overrideWith(_EmptyFiles.new),
        ],
        child: MaterialApp(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          theme: OmniNestTheme.dark(),
          home: const MobileShellScope(hosted: true, child: MobileTasksPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 个进行中 · 0 个失败'), findsOneWidget);
    verify(() => api.summary()).called(1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('任务行在手机与平板宽度展示进度和重试且无溢出', (tester) async {
    final task = TaskRecord(
      id: 'task-1',
      taskType: 'TRANSCODE',
      status: 'RUNNING',
      progress: 42,
      retryCount: 0,
      maxRetries: 3,
      createdAt: DateTime(2026, 11, 29),
    );
    for (final width in [360.0, 1280.0]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: kOmniNestLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
            theme: OmniNestTheme.dark(),
            home: MobileShellScope(
              hosted: true,
              child: Scaffold(
                body: SingleChildScrollView(
                  child: MobileTaskRow(task: task, onRetry: _noop),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('进行中'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
    }
  });

  testWidgets('失败导入任务提供重试与取消语义', (tester) async {
    const task = MediaImportQueueTask(
      id: 'import-1',
      title: 'clip.mov',
      status: MediaImportQueueStatus.failed,
      canRetry: true,
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          theme: OmniNestTheme.dark(),
          home: const MobileShellScope(
            hosted: true,
            child: Scaffold(
              body: MobileMediaImportTaskRow(
                task: task,
                onRetry: _noop,
                onCancel: _noop,
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('clip.mov'), findsOneWidget);
    expect(find.text('失败'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
  });
}

void _noop() {}

final _taskCapabilities = UserCapabilities.fromUser(
  UserProfile(
    id: 'user-1',
    username: 'user',
    role: 'USER',
    permissions: {'task:read'},
  ),
);

class _EmptyFiles extends FileBrowserController {
  @override
  Future<FileBrowserState> build() async =>
      const FileBrowserState(files: [], recycleBin: []);
}

class _MockTaskApi extends Mock implements TaskApi {}
