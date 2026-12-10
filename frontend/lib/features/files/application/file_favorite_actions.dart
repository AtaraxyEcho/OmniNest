import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/features/files/data/file_providers.dart';

/// 单个文件节点的收藏开关。
///
/// 阅读详情等跨 feature 场景只需要「把这个文件标成收藏/取消收藏」这一件事，
/// 走文件浏览器的选择器控制器会把整份浏览状态一起拖进来；这里只暴露写入口，
/// 读侧仍由 `fileNodeByIdProvider` 提供。
final fileFavoriteActionsProvider = Provider<FileFavoriteActions>(
  (ref) => FileFavoriteActions(ref),
);

class FileFavoriteActions {
  const FileFavoriteActions(this._ref);

  final Ref _ref;

  Future<void> setFavorited(String fileId, {required bool favorited}) async {
    final api = _ref.read(fileApiProvider);
    if (favorited) {
      await api.addFavorite(fileId);
      return;
    }
    await api.removeFavorite(fileId);
  }
}
