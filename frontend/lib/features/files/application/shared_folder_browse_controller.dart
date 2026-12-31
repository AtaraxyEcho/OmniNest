import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/domain/file_manager_models.dart';
import 'package:omninest/features/files/domain/public_share.dart';

/// 定向分享文件夹的浏览态。
class SharedFolderBrowse {
  const SharedFolderBrowse({
    required this.trail,
    required this.page,
    this.isLoadingMore = false,
  });

  /// 已进入的目录，末元素为当前目录；空表示停在分享根目录。
  final List<ShareChild> trail;
  final FilesSubPage<ShareChild> page;
  final bool isLoadingMore;

  ShareChild? get current => trail.isEmpty ? null : trail.last;
  bool get hasMore => page.page + 1 < page.totalPages;
}

/// 接收人浏览定向分享文件夹的状态：目录栈与分页都由应用层持有，
/// 展示层只发起动作和渲染结果。
final sharedFolderBrowseProvider = AsyncNotifierProvider.autoDispose<
  SharedFolderBrowseNotifier,
  SharedFolderBrowse?
>(SharedFolderBrowseNotifier.new);

class SharedFolderBrowseNotifier extends AsyncNotifier<SharedFolderBrowse?> {
  String _shareId = '';
  int _generation = 0;

  @override
  SharedFolderBrowse? build() {
    // Provider 销毁后再次进入会复用同一个 Notifier 字段：不递增代次会让
    // 关闭弹窗前发出的请求把旧目录结果写回新会话。
    ref.onDispose(() => _generation++);
    return null;
  }

  /// 打开某条分享的根目录。
  Future<void> open(String shareId) async {
    _shareId = shareId;
    await _load(const []);
  }

  /// 进入子目录。
  Future<void> descend(ShareChild folder) async {
    final current = state.asData?.value;
    await _load([...?current?.trail, folder]);
  }

  /// 返回上一级；已在根目录时不动作。
  Future<void> ascend() async {
    final current = state.asData?.value;
    if (current == null || current.trail.isEmpty) {
      return;
    }
    await _load(current.trail.sublist(0, current.trail.length - 1));
  }

  /// 重试当前目录。
  Future<void> retry() async {
    await _load(state.asData?.value?.trail ?? const []);
  }

  /// 追加加载当前目录的下一页子项，解决超过 50 项时截断问题。
  Future<void> loadMore() async {
    final current = state.asData?.value;
    if (current == null || current.isLoadingMore || !current.hasMore) {
      return;
    }
    final generation = _generation;
    state = AsyncData(
      SharedFolderBrowse(
        trail: current.trail,
        page: current.page,
        isLoadingMore: true,
      ),
    );
    try {
      final nextPage = await ref
          .read(fileRepositoryProvider)
          .listSharedFolderChildren(
            shareId: _shareId,
            parentId: current.trail.isEmpty ? null : current.trail.last.id,
            page: current.page.page + 1,
            size: current.page.size,
          );
      if (!ref.mounted || generation != _generation) {
        return;
      }
      final merged = FilesSubPage<ShareChild>(
        items: [...current.page.items, ...nextPage.items],
        page: nextPage.page,
        size: nextPage.size,
        totalElements: nextPage.totalElements,
        totalPages: nextPage.totalPages,
      );
      state = AsyncData(
        SharedFolderBrowse(
          trail: current.trail,
          page: merged,
          isLoadingMore: false,
        ),
      );
    } on Object {
      if (!ref.mounted || generation != _generation) {
        return;
      }
      state = AsyncData(
        SharedFolderBrowse(
          trail: current.trail,
          page: current.page,
          isLoadingMore: false,
        ),
      );
    }
  }

  Future<void> _load(List<ShareChild> trail) async {
    // 快速连点或返回后旧响应回写会让列表停在错误目录，按代次丢弃过期结果。
    final generation = ++_generation;
    state = const AsyncLoading();
    try {
      final page = await ref
          .read(fileRepositoryProvider)
          .listSharedFolderChildren(
            shareId: _shareId,
            parentId: trail.isEmpty ? null : trail.last.id,
          );
      // autoDispose：页面关闭后 Ref 已销毁，写 state 会抛 Bad state。
      if (!ref.mounted || generation != _generation) {
        return;
      }
      state = AsyncData(SharedFolderBrowse(trail: trail, page: page));
    } on Object catch (error, stackTrace) {
      if (!ref.mounted || generation != _generation) {
        return;
      }
      state = AsyncError(error, stackTrace);
    }
  }
}
