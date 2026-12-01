/// 文件模块提供给跨 Feature 仪表盘的只读契约。
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/core/log/dev_log.dart';
import 'package:omninest/features/files/data/file_providers.dart'
    show fileRepositoryProvider;
import 'package:omninest/features/files/domain/file_node.dart' show FileNode;

// 控制器库整份导出：选中/上传/分区/集成四组动作都是**扩展方法**，
// `show` 白名单无法列出无名扩展，过滤后桌面页只剩 build 与少数顶层成员。
export 'package:omninest/features/files/application/file_browser_controller.dart';
export 'package:omninest/features/files/application/file_browser_models.dart'
    show
        FileBrowserFileCategory,
        FileBrowserSortBy,
        FileBrowserState,
        FileBrowserViewMode,
        FileManagerSection;
export 'package:omninest/features/files/domain/file_duplicate_models.dart'
    show
        FileDuplicateGroup,
        FileDuplicateGroupPage,
        FileDuplicateItem,
        FileDuplicateTrashItemResult;
export 'package:omninest/features/files/domain/file_manager_models.dart'
    show
        ExternalStorageAccount,
        FileShareLink,
        FileShareRecipient,
        FileDuplicateSummary,
        FileStorageStats,
        FileVersion,
        FileTypeStats,
        FileUploadClientTask,
        FileUploadQueueItem,
        ImportTask,
        SharedFileItem,
        SharedSpaceUsage;
export 'package:omninest/features/files/domain/file_node.dart'
    show FileNode, FileNodePage, SpaceType;

/// 跨 Feature（全局搜索等）的文件预设：优先最近文件，为空时回退根目录。
final fileRecentEntriesProvider = FutureProvider<List<FileNode>>((ref) async {
  // 最近文件属于账号私有数据，换号必须重新取数。
  ref.watch(sessionEpochProvider);
  final repo = ref.watch(fileRepositoryProvider);
  try {
    final recent = await repo.listRecentFiles();
    if (recent.isNotEmpty) {
      return recent;
    }
  } on Exception catch (error) {
    devLog('最近文件加载失败，回退根目录: $error');
  }
  try {
    return await repo.listFiles();
  } on Exception catch (error) {
    devLog('根目录文件加载失败: $error');
    return const <FileNode>[];
  }
});

/// 跨 Feature 只读查询：按业务分类列出个人空间已托管的文件节点。
///
/// 分类过滤在后端数据库完成，`category` 取 `image`/`video`/`audio`/`novel`
/// 等编码，null 表示不筛选。阅读器封面候选走这一条：导入候选接口按
/// `isReaderFile` 过滤只返回书籍类型，永远列不出图片。
Future<List<FileNode>> listHostedFileNodes(
  Ref ref, {
  String? category,
  int size = 200,
}) async {
  final page = await ref
      .read(fileRepositoryProvider)
      .listFilesPage(category: category, size: size);
  return page.items;
}
