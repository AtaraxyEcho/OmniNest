import 'dart:async';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/environment.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:toastification/toastification.dart';
import 'package:omninest/core/network/api_client.dart';
import 'package:omninest/features/files/application/media_import_service.dart';
import 'package:omninest/features/files/data/file_api.dart';
import 'package:omninest/features/files/presentation/widgets/media_import_button.dart';
import 'package:omninest/features/tasks/data/task_api.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

void main() {
  // toastification 为全局单例，前一个用例销毁树后须清空 manager 避免后续 toast 不渲染。
  setUp(() {
    toastification.managers.clear();
    resetOmniFeedbackClearanceForTest();
  });

  tearDown(resetOmniFeedbackClearanceForTest);

  Widget buildButton(
    MediaImportFilePicker picker, {
    MediaImportService? importService,
    FutureOr<void> Function() onImportComplete = _noop,
    void Function(List<XFile> files, String spaceType)? onFilesPicked,
    List<String> acceptedExtensions = const <String>['jpg', 'png'],
    List<String> unsupportedExtensions = const <String>[],
    ImportButtonStyle style = ImportButtonStyle.iconButton,
    String? label,
    Color? color,
    bool allowSharedSpace = false,
    Size viewportSize = const Size(1280, 900),
  }) {
    return ProviderScope(
      overrides: [
        mediaImportFilePickerProvider.overrideWithValue(picker),
        if (importService != null)
          mediaImportServiceProvider.overrideWithValue(importService),
      ],
      child: ToastificationWrapper(
        config: omniFeedbackToastConfig,
        child: MaterialApp(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          builder:
              (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(size: viewportSize),
                child: child!,
              ),
          home: Navigator(
            onGenerateRoute:
                (_) => MaterialPageRoute<void>(
                  builder:
                      (_) => Scaffold(
                        body: MediaImportButton(
                          subsystemDirectory: 'Photos',
                          acceptedExtensions: acceptedExtensions,
                          unsupportedExtensions: unsupportedExtensions,
                          onImportComplete: onImportComplete,
                          onFilesPicked: onFilesPicked,
                          allowSharedSpace: allowSharedSpace,
                          style: style,
                          label: label,
                          color: color,
                        ),
                      ),
                ),
          ),
        ),
      ),
    );
  }

  testWidgets('filled 样式支持自定义文案', (tester) async {
    await tester.pumpWidget(
      buildButton(
        (_) async => const <XFile>[],
        style: ImportButtonStyle.filledButton,
        label: '导入书籍',
      ),
    );

    expect(find.byType(FilledButton), findsOneWidget);
    expect(find.text('导入书籍'), findsOneWidget);
  });

  testWidgets('outlined 样式支持整体前景色覆盖', (tester) async {
    await tester.pumpWidget(
      buildButton(
        (_) async => const <XFile>[],
        style: ImportButtonStyle.outlinedButton,
        label: '导入文件',
        color: const Color(0xFF123456),
      ),
    );

    final button = tester.widget<OutlinedButton>(find.byType(OutlinedButton));
    expect(button.style?.foregroundColor?.resolve({}), const Color(0xFF123456));
    expect(find.text('导入文件'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // toast 计时器需要在用例结束前冲刷，避免残留 pending timer。
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('文件选择期间禁止重复打开原生选择器', (tester) async {
    final completer = Completer<List<XFile>>();
    var calls = 0;
    List<XTypeGroup>? capturedGroups;
    await tester.pumpWidget(
      buildButton((groups) {
        calls++;
        capturedGroups = groups;
        return completer.future;
      }),
    );

    await tester.tap(find.byTooltip('导入文件'));
    await tester.pump();
    await tester.tap(find.byType(IconButton));
    await tester.pump();

    expect(calls, 1);
    expect(capturedGroups?.single.extensions, <String>['jpg', 'png']);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    completer.complete(const <XFile>[]);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.cloud_upload_outlined), findsOneWidget);
  });

  testWidgets('原生选择器异常时恢复按钮并显示错误反馈', (tester) async {
    await tester.pumpWidget(
      buildButton((groups) async => throw StateError('picker failed')),
    );

    await tester.tap(find.byTooltip('导入文件'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('导入失败'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_upload_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
    // toast 计时器需要在用例结束前冲刷，避免残留 pending timer。
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('选择器返回不支持的格式时显示明确反馈且不启动导入', (tester) async {
    await tester.pumpWidget(
      buildButton(
        (_) async => <XFile>[
          XFile(
            'photo.webp',
            name: 'photo.webp',
            mimeType: 'image/webp',
            length: 3,
            bytes: Uint8List.fromList(<int>[1, 2, 3]),
          ),
        ],
        acceptedExtensions: const <String>['jpg', 'png', 'webp'],
        unsupportedExtensions: const <String>['webp'],
      ),
    );

    await tester.tap(find.byTooltip('导入文件'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.textContaining('不支持以下文件格式'), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byIcon(Icons.cloud_upload_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
    // toast 计时器需要在用例结束前冲刷，避免残留 pending timer。
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('关闭导入错误弹窗时保留嵌套导航中的业务页面', (tester) async {
    final service = _StubMediaImportService(parentId: null);
    final file = XFile(
      'photo.jpg',
      name: 'photo.jpg',
      mimeType: 'image/jpeg',
      length: 3,
      bytes: Uint8List.fromList(<int>[1, 2, 3]),
    );
    await tester.pumpWidget(
      buildButton(
        (_) async => <XFile>[file],
        importService: service,
        viewportSize: const Size(390, 844),
      ),
    );

    unawaited(
      tester
          .state<MediaImportButtonState>(find.byType(MediaImportButton))
          .importFiles(<XFile>[file]),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
    expect(find.text('导入失败'), findsOneWidget);

    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();

    expect(find.byType(MediaImportButton), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    expect(tester.takeException(), isNull);
    // toast 计时器需要在用例结束前冲刷，避免残留 pending timer。
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('导入完成后关闭弹窗并且只刷新一次业务页面', (tester) async {
    var refreshCount = 0;
    final service = _StubMediaImportService(parentId: 'photos');
    final file = XFile(
      'photo.jpg',
      name: 'photo.jpg',
      mimeType: 'image/jpeg',
      length: 3,
      bytes: Uint8List.fromList(<int>[1, 2, 3]),
    );
    await tester.pumpWidget(
      buildButton(
        (_) async => <XFile>[file],
        importService: service,
        onImportComplete: () => refreshCount++,
        viewportSize: const Size(390, 844),
      ),
    );

    unawaited(
      tester
          .state<MediaImportButtonState>(find.byType(MediaImportButton))
          .importFiles(<XFile>[file]),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MediaImportButton), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    expect(refreshCount, 1);
    expect(tester.takeException(), isNull);
    // toast 计时器需要在用例结束前冲刷，避免残留 pending timer。
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('导入完成后先关闭进度弹窗再等待页面刷新', (tester) async {
    final refreshCompleter = Completer<void>();
    final service = _StubMediaImportService(parentId: 'photos');
    final file = XFile(
      'photo.jpg',
      name: 'photo.jpg',
      mimeType: 'image/jpeg',
      length: 3,
      bytes: Uint8List.fromList(<int>[1, 2, 3]),
    );
    await tester.pumpWidget(
      buildButton(
        (_) async => <XFile>[file],
        importService: service,
        onImportComplete: () => refreshCompleter.future,
        viewportSize: const Size(390, 844),
      ),
    );

    unawaited(
      tester
          .state<MediaImportButtonState>(find.byType(MediaImportButton))
          .importFiles(<XFile>[file]),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    refreshCompleter.complete();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.textContaining('已导入 1 个文件'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_upload_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
    // toast 计时器需要在用例结束前冲刷，避免残留 pending timer。
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('导入完成后的列表刷新失败时显示独立反馈', (tester) async {
    final service = _StubMediaImportService(parentId: 'photos');
    final file = XFile(
      'photo.jpg',
      name: 'photo.jpg',
      mimeType: 'image/jpeg',
      length: 3,
      bytes: Uint8List.fromList(<int>[1, 2, 3]),
    );
    await tester.pumpWidget(
      buildButton(
        (_) async => <XFile>[file],
        importService: service,
        onImportComplete: () => throw StateError('refresh failed'),
        viewportSize: const Size(390, 844),
      ),
    );

    unawaited(
      tester
          .state<MediaImportButtonState>(find.byType(MediaImportButton))
          .importFiles(<XFile>[file]),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('文件已导入，但列表刷新失败。'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_upload_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
    // toast 计时器需要在用例结束前冲刷，避免残留 pending timer。
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('页面退出会取消仍在进行的媒体导入且不访问已卸载状态', (tester) async {
    final service = _BlockingMediaImportService();
    final file = XFile(
      'photo.jpg',
      name: 'photo.jpg',
      mimeType: 'image/jpeg',
      length: 3,
      bytes: Uint8List.fromList(<int>[1, 2, 3]),
    );
    await tester.pumpWidget(
      buildButton(
        (_) async => <XFile>[file],
        importService: service,
        viewportSize: const Size(390, 844),
      ),
    );

    unawaited(
      tester
          .state<MediaImportButtonState>(find.byType(MediaImportButton))
          .importFiles(<XFile>[file]),
    );
    await tester.pump();
    await service.started.future;

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    expect(service.cancellationToken?.isCancelled, isTrue);
    expect(tester.takeException(), isNull);
    // toast 计时器需要在用例结束前冲刷，避免残留 pending timer。
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('队列模式禁止共享空间时直接以个人空间回调', (tester) async {
    final picked = <String>[];
    await tester.pumpWidget(
      buildButton(
        (_) async => <XFile>[
          XFile(
            'book.epub',
            name: 'book.epub',
            mimeType: 'application/epub+zip',
            length: 3,
            bytes: Uint8List.fromList(<int>[1, 2, 3]),
          ),
        ],
        acceptedExtensions: const <String>['epub'],
        onFilesPicked: (files, spaceType) {
          picked.add(spaceType);
        },
      ),
    );

    await tester.tap(find.byTooltip('导入文件'));
    await tester.pumpAndSettle();

    expect(picked, <String>['PERSONAL']);
    expect(find.byType(Dialog), findsNothing);
    expect(tester.takeException(), isNull);
    // toast 计时器需要在用例结束前冲刷，避免残留 pending timer。
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('队列模式允许共享空间时弹出空间选择并回传选择结果', (tester) async {
    final picked = <String>[];
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      buildButton(
        (_) async => <XFile>[
          XFile(
            'book.epub',
            name: 'book.epub',
            mimeType: 'application/epub+zip',
            length: 3,
            bytes: Uint8List.fromList(<int>[1, 2, 3]),
          ),
        ],
        acceptedExtensions: const <String>['epub'],
        allowSharedSpace: true,
        onFilesPicked: (files, spaceType) {
          picked.add(spaceType);
        },
      ),
    );

    await tester.tap(find.byTooltip('导入文件'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('选择导入位置'), findsOneWidget);
    await tester.tap(find.text('共享空间'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '确定'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(picked, <String>['SHARED']);
    expect(tester.takeException(), isNull);
    // toast 计时器需要在用例结束前冲刷，避免残留 pending timer。
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });
}

void _noop() {}

class _StubMediaImportService extends MediaImportService {
  _StubMediaImportService({required this.parentId})
    : super(_UnusedFileApi(), _UnusedTaskApi());

  final String? parentId;

  @override
  Future<String?> ensureDefaultDirectory({
    required String directoryName,
    String? spaceType,
  }) async {
    return parentId;
  }

  @override
  Future<List<String>> importFiles({
    required List<XFile> files,
    required String parentId,
    String? spaceType,
    bool reuseExistingFiles = false,
    ImportProgressCallback? onProgress,
    MediaImportCancellationToken? cancellationToken,
  }) async {
    return files.map((file) => file.name).toList();
  }

  @override
  Future<MediaImportBatchResult> importFilesDetailed({
    required List<XFile> files,
    required String parentId,
    String? spaceType,
    bool reuseExistingFiles = false,
    ImportProgressCallback? onProgress,
    MediaImportCancellationToken? cancellationToken,
  }) async {
    return MediaImportBatchResult(
      imported: files
          .map((file) => ImportedMediaFile(fileName: file.name, fileNodeId: ''))
          .toList(growable: false),
      failures: const <MediaImportFailure>[],
    );
  }
}

class _UnusedFileApi extends FileApi {
  _UnusedFileApi()
    : super(
        ApiClient(
          const AppEnvironment(
            apiBaseUrl: 'http://localhost:8080/api/v1',
            wsBaseUrl: 'ws://localhost:8080/ws',
          ),
        ),
      );
}

class _UnusedTaskApi extends TaskApi {
  _UnusedTaskApi()
    : super(
        ApiClient(
          const AppEnvironment(
            apiBaseUrl: 'http://localhost:8080/api/v1',
            wsBaseUrl: 'ws://localhost:8080/ws',
          ),
        ),
      );
}

class _BlockingMediaImportService extends MediaImportService {
  _BlockingMediaImportService() : super(_UnusedFileApi(), _UnusedTaskApi());

  final Completer<void> started = Completer<void>();
  MediaImportCancellationToken? cancellationToken;

  @override
  Future<String?> ensureDefaultDirectory({
    required String directoryName,
    String? spaceType,
  }) async {
    return 'photos';
  }

  @override
  Future<List<String>> importFiles({
    required List<XFile> files,
    required String parentId,
    String? spaceType,
    bool reuseExistingFiles = false,
    ImportProgressCallback? onProgress,
    MediaImportCancellationToken? cancellationToken,
  }) async {
    this.cancellationToken = cancellationToken;
    final completer = Completer<List<String>>();
    cancellationToken?.addListener(
      () => completer.completeError(const MediaImportCancelledException()),
    );
    started.complete();
    return completer.future;
  }

  @override
  Future<MediaImportBatchResult> importFilesDetailed({
    required List<XFile> files,
    required String parentId,
    String? spaceType,
    bool reuseExistingFiles = false,
    ImportProgressCallback? onProgress,
    MediaImportCancellationToken? cancellationToken,
  }) async {
    this.cancellationToken = cancellationToken;
    final completer = Completer<MediaImportBatchResult>();
    cancellationToken?.addListener(
      () => completer.completeError(const MediaImportCancelledException()),
    );
    started.complete();
    return completer.future;
  }
}
