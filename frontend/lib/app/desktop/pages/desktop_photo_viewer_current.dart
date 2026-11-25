part of 'desktop_photo_viewer_page.dart';

/// 当前照片解析：详情缓存 → 浏览作用域 → 列表页。
///
/// 抽到 part 里只为把页面文件留在源码行数棘轮内：它只读 provider，
/// 不触碰页面状态，语义上仍属于查看器。
extension _ViewerCurrentPhoto on _DesktopPhotoViewerPageState {
  PhotoItem? _currentPhoto() {
    final detail = ref.read(photoDetailProvider(_currentId)).asData?.value;
    if (detail != null) return detail;
    final browseScope = ref.read(photoBrowseScopeProvider);
    if (browseScope.contains(_currentId)) {
      for (final item in browseScope.photos) {
        if (item.id == _currentId) return item;
      }
    }
    final items = ref.read(photoListProvider).asData?.value.items;
    if (items == null) return null;
    for (final item in items) {
      if (item.id == _currentId) return item;
    }
    return null;
  }
}
