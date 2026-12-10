import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/features/files/domain/file_node.dart';
import 'package:omninest/features/files/presentation/widgets/file_node_actions.dart';

/// 行内「更多」抽屉与桌面右键菜单共用 [buildFileNodeMenuDescriptors]。
///
/// 这组用例锁的是**规则本身**：回收站只留恢复/粉碎、文件夹不出现文件专属项、
/// 回调缺省的能力不出现。抽屉若另写一套 `if`，这里会立刻红。
void main() {
  const folder = FileNode(
    id: 'f-1',
    parentId: null,
    name: 'Documents',
    isFolder: true,
    nodeType: 'FOLDER',
    normalizedPath: '/Documents',
    sizeBytes: 0,
    updatedAt: null,
  );
  const file = FileNode(
    id: 'n-1',
    parentId: null,
    name: 'notes.md',
    isFolder: false,
    nodeType: 'FILE',
    normalizedPath: '/notes.md',
    sizeBytes: 128,
    updatedAt: null,
  );

  FileNodeActionCallbacks fullActions() => FileNodeActionCallbacks(
    onOpen: (_) {},
    onRename: (_) {},
    onDelete: (_) {},
    onPurge: (_) {},
    onRestore: (_) {},
    onCopy: (_) {},
    onShowVersions: (_) {},
    onMove: (_) {},
    onMoveToSharedSpace: (_) {},
    onMoveToPersonalSpace: (_) {},
    onDownload: (_) {},
    onShare: (_) {},
    onPreview: (_) {},
    onToggleFavorite: (_) {},
  );

  Future<List<FileNodeMenuDescriptor>> descriptorsOf(
    WidgetTester tester, {
    required FileNode node,
    required bool recycle,
    bool favorites = false,
    FileNodeActionCallbacks? actions,
    bool? favorited,
  }) async {
    late List<FileNodeMenuDescriptor> result;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
        home: Builder(
          builder: (context) {
            result = buildFileNodeMenuDescriptors(
              context,
              file: node,
              actions: actions ?? fullActions(),
              showingRecycleBin: recycle,
              showingFavorites: favorites,
              favorited: favorited,
            );
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    return result;
  }

  testWidgets('回收站只保留恢复与粉碎', (tester) async {
    final result = await descriptorsOf(tester, node: file, recycle: true);
    expect(result.map((d) => d.action), [
      FileNodeMenuAction.restore,
      FileNodeMenuAction.purge,
    ]);
    expect(result.last.destructive, isTrue, reason: '粉碎是危险动作');
  });

  testWidgets('文件夹不出现在文件专属项，且带打开', (tester) async {
    final result = await descriptorsOf(tester, node: folder, recycle: false);
    final actions = result.map((d) => d.action).toSet();
    expect(actions, contains(FileNodeMenuAction.open));
    expect(actions, contains(FileNodeMenuAction.rename));
    expect(actions, contains(FileNodeMenuAction.move));
    for (final fileOnly in [
      FileNodeMenuAction.versions,
      FileNodeMenuAction.copy,
      FileNodeMenuAction.download,
      FileNodeMenuAction.share,
      FileNodeMenuAction.preview,
      FileNodeMenuAction.favorite,
    ]) {
      expect(actions, isNot(contains(fileOnly)), reason: '$fileOnly 仅文件有');
    }
    expect(actions, contains(FileNodeMenuAction.delete));
  });

  testWidgets('回调缺省的能力不出现在抽屉里', (tester) async {
    final result = await descriptorsOf(
      tester,
      node: file,
      recycle: false,
      actions: const FileNodeActionCallbacks(onDelete: _noop),
    );
    expect(result.map((d) => d.action), [FileNodeMenuAction.delete]);
  });

  testWidgets('收藏项文案随实际收藏态切换', (tester) async {
    final favorited = await descriptorsOf(
      tester,
      node: file,
      recycle: false,
      favorited: true,
    );
    final notFavorited = await descriptorsOf(
      tester,
      node: file,
      recycle: false,
      favorited: false,
    );
    String labelOf(List<FileNodeMenuDescriptor> list) =>
        list.firstWhere((d) => d.action == FileNodeMenuAction.favorite).label;
    expect(labelOf(favorited), isNot(labelOf(notFavorited)));
  });
}

void _noop(FileNode _) {}
