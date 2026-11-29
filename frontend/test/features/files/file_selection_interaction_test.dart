import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/app_theme_palette.dart';
import 'package:omninest/features/files/domain/file_node.dart';
import 'package:omninest/features/files/presentation/widgets/file_list.dart';
import 'package:omninest/features/files/presentation/widgets/file_node_actions.dart';
import 'package:omninest/features/files/presentation/widgets/files_check_mark.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

void main() {
  test('托管文件浏览器保留上传、拖放与规范列表入口', () {
    final pageSource = Directory('lib/features/files/presentation/pages')
        .listSync()
        .whereType<File>()
        .where(
          (file) => file.uri.pathSegments.last.startsWith('file_browser_page'),
        )
        .map((file) => file.readAsStringSync())
        .join('\n');
    final dropSource = [
      'lib/features/files/presentation/widgets/file_drop_upload_surface.dart',
      'lib/app/desktop/pages/desktop_files_drop.dart',
    ].map((path) => File(path).readAsStringSync()).join('\n');

    expect(pageSource, contains('Icons.upload_file_rounded'));
    expect(RegExp('FileDropUploadSurface\\(').allMatches(pageSource).length, 1);
    // 选择器已收进 FilePick 平台层（内部才调 file_selector 的 openFiles），
    // 页面只认这个入口：绕开它自己拉插件、或入口被删掉，都该让本断言失败。
    expect(pageSource, contains('FilePick.openMultipleFiles()'));
    expect(pageSource, isNot(contains('_FileNavBadge')));
    expect(pageSource, contains('_MobileFolderHeader('));
    expect(pageSource, contains('controller.goToBreadcrumb'));
    expect(pageSource, contains('state.viewMode.name'));
    expect(pageSource, contains('FileTableView('));
    expect(pageSource, contains('FileList('));
    expect(pageSource, isNot(contains('Widget _buildFileList(')));
    expect(dropSource, contains('expandDroppedItems('));
    expect(dropSource, contains('BrowserFileDropTarget('));
  });

  testWidgets('列表常态单击检视双击打开且多选态由长按进入', (tester) async {
    FileNode? opened;
    FileNode? previewed;
    String? selectedId;
    final inspected = <String>[];
    await tester.pumpWidget(
      _filesApp(
        FileList(
          files: _files,
          showingRecycleBin: false,
          enabled: true,
          actions: FileNodeActionCallbacks(
            onRename: (_) {},
            onDelete: (_) {},
            onPurge: (_) {},
            onRestore: (_) {},
            onOpen: (file) => opened = file,
            onPreview: (file) => previewed = file,
            onToggleSelection: (id) => selectedId = id,
            onInspect: inspected.add,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 常态：无复选框，单击进入检视（Toggle 语义由 controller 实现）。
    expect(find.byType(FilesCheckMark), findsNothing);
    await tester.tap(find.text('Documents'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(inspected, ['folder-1']);
    expect(opened, isNull);
    expect(selectedId, isNull);

    await tester.tap(find.text('notes.txt'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(inspected, ['folder-1', 'file-1']);
    expect(previewed, isNull);

    // 双击 = 打开/预览。
    await tester.tap(find.text('Documents'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Documents'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(opened?.id, 'folder-1');

    // 长按行进入多选：触发选择回调，Checkbox 尚未渲染（由页面状态驱动）。
    await tester.longPress(find.text('notes.txt'));
    expect(selectedId, 'file-1');
  });

  testWidgets('列表多选态显示复选框且点击行切换选择', (tester) async {
    String? selectedId;
    FileNode? opened;
    await tester.pumpWidget(
      _filesApp(
        FileList(
          files: _files,
          showingRecycleBin: false,
          enabled: true,
          selectionActive: true,
          selectedFileIds: const {'file-1'},
          actions: FileNodeActionCallbacks(
            onRename: (_) {},
            onDelete: (_) {},
            onPurge: (_) {},
            onRestore: (_) {},
            onOpen: (file) => opened = file,
            onPreview: (_) {},
            onToggleSelection: (id) => selectedId = id,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FilesCheckMark), findsNWidgets(2));
    expect(
      tester.widget<FilesCheckMark>(find.byType(FilesCheckMark).last).value,
      isTrue,
      reason: 'file-1 已选中',
    );

    // 多选态下点击行 = 切换选择而不是打开。
    await tester.tap(find.text('Documents'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(selectedId, 'folder-1');
    expect(opened, isNull);

    await tester.tap(find.byType(FilesCheckMark).first);
    await tester.pump(const Duration(milliseconds: 400));
    expect(selectedId, 'folder-1');
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('文件列表支持键盘打开文件夹', (tester) async {
    FileNode? opened;
    await tester.pumpWidget(
      _filesApp(
        FileList(
          files: [_files.first],
          showingRecycleBin: false,
          enabled: true,
          actions: FileNodeActionCallbacks(
            onRename: (_) {},
            onDelete: (_) {},
            onPurge: (_) {},
            onRestore: (_) {},
            onOpen: (file) => opened = file,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(opened?.id, 'folder-1');
  });
}

Widget _filesApp(Widget child) {
  return MaterialApp(
    theme: OmniNestTheme.from(AppThemePalette.dark),
    localizationsDelegates: kOmniNestLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );
}

final List<FileNode> _files = <FileNode>[
  FileNode(
    id: 'folder-1',
    parentId: null,
    name: 'Documents',
    isFolder: true,
    nodeType: 'FOLDER',
    normalizedPath: '/Documents',
    sizeBytes: 0,
    updatedAt: DateTime(2026, 7, 13),
  ),
  FileNode(
    id: 'file-1',
    parentId: null,
    name: 'notes.txt',
    isFolder: false,
    nodeType: 'FILE',
    normalizedPath: '/notes.txt',
    mimeType: 'text/plain',
    sizeBytes: 128,
    updatedAt: DateTime(2026, 7, 13),
  ),
];
