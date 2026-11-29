part of 'file_browser_controller.dart';

extension FileBrowserUploadQueuePaging on FileBrowserController {
  /// 服务端上传会话滚动续载：按 uploadId 去重追加，空页钳断终止条件。
  Future<void> loadMoreUploadQueue() async {
    final current = _currentState;
    final meta = current?.uploadQueueMeta;
    if (current == null ||
        meta == null ||
        current.isBusy ||
        current.section != FileManagerSection.uploadQueue ||
        current.uploadQueue.length >= meta.totalElements ||
        meta.page + 1 >= meta.totalPages) {
      return;
    }
    await _runAction(FileOperation.loadUploadQueue, () async {
      final result = await _repository.listUploadQueuePage(
        page: meta.page + 1,
        size: meta.size,
      );
      final latest = _currentState;
      if (latest == null ||
          latest.section != FileManagerSection.uploadQueue ||
          latest.uploadQueueMeta.page != meta.page) {
        return;
      }
      final loaded = latest.uploadQueue;
      final seen = loaded.map((item) => item.uploadId).toSet();
      final merged = <FileUploadQueueItem>[
        ...loaded,
        ...result.items.where((item) => seen.add(item.uploadId)),
      ];
      final effectiveMeta =
          result.items.isEmpty
              ? FilesSubPageMeta(
                page: result.page,
                size: result.size,
                totalElements: merged.length,
                totalPages: result.page + 1,
              )
              : FilesSubPageMeta(
                page: result.page,
                size: result.size,
                totalElements: result.totalElements,
                totalPages: result.totalPages,
              );
      _emitState(
        latest.copyWith(uploadQueue: merged, uploadQueueMeta: effectiveMeta),
      );
    });
  }
}
