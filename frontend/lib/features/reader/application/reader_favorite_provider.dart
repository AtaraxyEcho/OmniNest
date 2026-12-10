import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/features/files/application/file_favorite_actions.dart';
import 'package:omninest/features/files/application/file_node_providers.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';

/// 书籍的收藏态。
///
/// 阅读条目本身没有独立的收藏字段，原型的「心形」落在条目源文件的收藏位上：
/// 收藏是跨模块的用户级标记，写在文件节点上才能与文件空间的收藏列表保持同一份真相。
final readerItemFavoriteProvider = FutureProvider.autoDispose
    .family<bool, String>((ref, itemId) async {
      final detail = await ref.watch(readerItemDetailProvider(itemId).future);
      final fileNodeId = detail.item.fileNodeId;
      if (fileNodeId == null || fileNodeId.isEmpty) {
        return false;
      }
      final node = await ref.watch(fileNodeByIdProvider(fileNodeId).future);
      return node.favorited;
    });

/// 切换书籍收藏态；失败时抛出，由展示层本地化后提示。
Future<void> setReaderItemFavorited(
  WidgetRef ref, {
  required String itemId,
  required String fileNodeId,
  required bool favorited,
}) async {
  await ref
      .read(fileFavoriteActionsProvider)
      .setFavorited(fileNodeId, favorited: favorited);
  ref.invalidate(fileNodeByIdProvider(fileNodeId));
  ref.invalidate(readerItemFavoriteProvider(itemId));
}
