import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/desktop/pages/desktop_files_page.dart';
import 'package:omninest/app/realtime_providers.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/core/widgets/top_bar_search_focus.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/domain/file_node.dart';

import '../../app/desktop/desktop_test_harness.dart';

/// 桌面 Files 搜索槽：支持的分区可聚焦并就地过滤，不支持的分区不渲染搜索槽。
class _FixedSectionController extends FileBrowserController {
  _FixedSectionController(this.initialState);

  final FileBrowserState initialState;

  @override
  Future<FileBrowserState> build() async => initialState;

  @override
  Future<void> loadSection(
    FileManagerSection section, {
    bool background = false,
  }) async {}

  @override
  Future<void> refreshForRealtime() async {}
}

Future<void> _pumpFiles(WidgetTester tester, FileManagerSection section) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final container = ProviderScope(
    overrides: [
      ...desktopSeedOverrides(),
      realtimeCoordinatorProvider.overrideWith((ref) => null),
      fileBrowserControllerProvider.overrideWith(
        () => _FixedSectionController(
          FileBrowserState(
            section: section,
            files: const [
              FileNode(
                id: 'file-1',
                parentId: null,
                name: 'notes.txt',
                isFolder: false,
                nodeType: 'FILE',
                normalizedPath: '/notes.txt',
                sizeBytes: 1024,
                updatedAt: null,
              ),
            ],
            recycleBin: const [],
            fileTotalElements: 1,
            fileTotalPages: 1,
          ),
        ),
      ),
    ],
    child: wrapDesktop(
      DesktopShellScope(
        hosted: false,
        child: DesktopFilesPage(initialSection: section),
      ),
      viewport: const Size(1440, 900),
    ),
  );
  await tester.pumpWidget(container);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 320));
  await tester.pump(const Duration(milliseconds: 320));
}

void main() {
  testWidgets('全部文件分区：搜索槽可聚焦、输入后就地过滤且无旧键帽', (tester) async {
    await _pumpFiles(tester, FileManagerSection.allFiles);

    final field = find.byKey(const ValueKey<String>('desktop-files-search'));
    expect(field, findsOneWidget);
    expect(find.text(topBarSearchKeycapLabel), findsNothing);
    await tester.tap(field);
    await tester.pump();
    final textField = tester.widget<TextField>(field);
    expect(FocusManager.instance.primaryFocus, same(textField.focusNode));

    await tester.enterText(field, 'missing');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('notes.txt'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('上传队列分区：不渲染文件搜索槽', (tester) async {
    await _pumpFiles(tester, FileManagerSection.uploadQueue);

    expect(
      find.byKey(const ValueKey<String>('desktop-files-search')),
      findsNothing,
    );
    expect(find.text(topBarSearchKeycapLabel), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
