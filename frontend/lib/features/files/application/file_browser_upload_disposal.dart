part of 'file_browser_controller.dart';

/// 文件浏览器释放时终止全部在途上传运行态，防止登出或切号后直连对象存储的上传
/// 继续执行并在进度回调里访问已销毁的 Notifier。
extension _FileBrowserUploadDisposal on FileBrowserController {
  void _cancelAllUploadRuntimes() {
    for (final runtime in _uploadRuntimes.values.toList()) {
      runtime.removed = true;
      for (final cancellation in runtime.activeCancellations.toList()) {
        cancellation.cancel();
      }
      runtime.activeCancellations.clear();
    }
    _uploadRuntimes.clear();
    _pendingConflicts.clear();
  }
}

/// 桌面命令面板与初始链接安全打开目录的公共扩展，避免初始化竞态、面包屑错乱与未捕获异常。
extension FileBrowserShortcutNavigation on FileBrowserController {
  Future<void> openFolderFromShortcut(FileNode folder) async {
    try {
      await _awaitReady();
      if (!uploadRef.mounted) return;
      if (folder.spaceType == SpaceType.shared) {
        await openSharedSpaceFolder(folder, breadcrumbs: [folder]);
      } else {
        await openFolder(folder, breadcrumbs: [folder]);
      }
    } on Object {
      // 错误已由 _runAction 写入 lastActionError，调用方不再产生未捕获异步异常。
    }
  }
}
