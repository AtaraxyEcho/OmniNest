part of 'desktop_files_page.dart';

extension _DesktopFilesDrop on _DesktopFilesPageState {
  Future<void> _handleDroppedItems(
    List<DropItem> droppedItems,
    FileBrowserController controller,
    FileBrowserState? state,
  ) async {
    await _handleDroppedFiles(
      await expandDroppedItems(droppedItems),
      controller,
      state,
    );
  }

  Future<void> _handleDroppedFiles(
    List<XFile> files,
    FileBrowserController controller,
    FileBrowserState? state,
  ) async {
    if (!mounted || files.isEmpty) {
      return;
    }
    await _upload(files, controller, state);
  }

  Widget _uploadDropTarget(
    Widget content, {
    required bool canUpload,
    required FileBrowserController controller,
    required FileBrowserState? state,
  }) {
    if (kIsWeb) {
      return BrowserFileDropTarget(
        enabled: canUpload,
        onFilesDropped:
            (files) => _handleDroppedFiles(files, controller, state),
        onDragChanged: (value) {
          _setDragging(value);
          if (!value) _clearExternalHover();
        },
        onDragUpdated:
            (globalPosition) => _trackExternalHover(globalPosition, controller),
        child: content,
      );
    }
    if (!PlatformCapabilities.current().supportsDragAndDropUpload) {
      return content;
    }
    return DropTarget(
      enable: canUpload,
      onDragEntered: (_) => _setDragging(true),
      onDragExited: (_) {
        _setDragging(false);
        _clearExternalHover();
      },
      onDragUpdated:
          (details) => _trackExternalHover(details.globalPosition, controller),
      onDragDone: (details) {
        _setDragging(false);
        _clearExternalHover();
        unawaited(_handleDroppedItems(details.files, controller, state));
      },
      child: content,
    );
  }
}
