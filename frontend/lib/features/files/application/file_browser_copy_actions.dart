part of 'file_browser_controller.dart';

/// 提供文件模块的存储摘要只读视图。
final fileStorageStatsProvider = FutureProvider<FileStorageStats>((ref) {
  ref.watch(sessionEpochProvider);
  return ref.watch(fileApiProvider).storageStats();
});

/// 批量复制结果；逐项提交后失败时，已完成副本不会回滚。
class FileBatchCopyResult {
  const FileBatchCopyResult({required this.completed, required this.failed});

  final int completed;
  final int failed;

  bool get hasFailures => failed > 0;
}

/// 定向分享批量转存结果；失败的已提交副本不会回滚。
class FileBatchTransferResult {
  const FileBatchTransferResult({
    required this.completed,
    required this.failed,
  });

  final int completed;
  final int failed;

  bool get hasFailures => failed > 0;
}

extension FileBrowserCopyActions on FileBrowserController {
  FileShareTransferRepository get _shareTransferRepository {
    final repository = _repository;
    if (repository is! FileShareTransferRepository) {
      throw const AppException(
        code: AppErrorCodes.operationFailed,
        message: AppErrorCodes.operationFailed,
      );
    }
    return repository as FileShareTransferRepository;
  }

  void _requireTransferableShare(SharedFileItem item) {
    if (!item.canTransfer) {
      throw const AppException(
        code: AppErrorCodes.forbidden,
        message: AppErrorCodes.forbidden,
      );
    }
  }

  Future<ShareTransferResult> transferShare(
    SharedFileItem item, {
    String? targetParentId,
  }) async {
    return _runAction(FileOperation.copy, () async {
      _requireTransferableShare(item);
      final result = await _shareTransferRepository.transferShare(
        shareId: item.shareId,
        targetParentId: targetParentId,
      );
      registerFileEcho([result.targetNodeId]);
      return result;
    });
  }

  /// 批量转存按选择顺序逐项提交，避免并发复制放大后端负载。
  Future<FileBatchTransferResult> transferShares(
    Iterable<SharedFileItem> items, {
    String? targetParentId,
  }) async {
    final shares = items.toList(growable: false);
    if (shares.isEmpty) {
      return const FileBatchTransferResult(completed: 0, failed: 0);
    }
    return _runAction(FileOperation.copy, () async {
      final repository = _shareTransferRepository;
      var completed = 0;
      var failed = 0;
      Object? lastError;
      final transferredIds = <String>[];
      for (final item in shares) {
        try {
          _requireTransferableShare(item);
          final result = await repository.transferShare(
            shareId: item.shareId,
            targetParentId: targetParentId,
          );
          transferredIds.add(result.targetNodeId);
          completed++;
        } on Object catch (error) {
          failed++;
          lastError = error;
        }
      }
      registerFileEcho(transferredIds);
      if (lastError != null) {
        _recordActionError(FileOperation.copy, lastError);
      }
      return FileBatchTransferResult(completed: completed, failed: failed);
    });
  }

  /// 复制文件到目标目录；spaceType 为空时沿用后端旧契约。
  Future<void> copyFile(
    FileNode file,
    String? targetParentId, {
    String? spaceType,
  }) async {
    registerFileEcho([file.id]);
    await _runAction(FileOperation.copy, () async {
      await _repository.copyFile(
        fileId: file.id,
        targetParentId: targetParentId,
        spaceType: spaceType,
      );
      _clearSelection();
      await refreshFileNodesForCurrentSection();
    });
  }

  /// 将选中文件逐个复制到个人空间根目录，并显式传递目标空间。
  Future<FileBatchCopyResult> copyFilesToPersonal(
    Iterable<FileNode> files,
  ) async {
    final nodes = files.toList(growable: false);
    if (nodes.isEmpty) {
      return const FileBatchCopyResult(completed: 0, failed: 0);
    }
    return _runAction(FileOperation.copy, () async {
      var completed = 0;
      var failed = 0;
      Object? lastError;
      for (final node in nodes) {
        try {
          await _repository.copyFile(fileId: node.id, spaceType: 'PERSONAL');
          completed++;
        } on Object catch (error) {
          failed++;
          lastError = error;
        }
      }
      if (lastError != null) {
        _recordActionError(FileOperation.copy, lastError);
      }
      _clearSelection();
      try {
        await refreshFileNodesForCurrentSection();
      } on Object catch (error) {
        // 副本已经逐项提交成功，列表刷新失败不能把已完成结果改报为全部失败。
        _recordActionError(FileOperation.copy, error);
      }
      return FileBatchCopyResult(completed: completed, failed: failed);
    });
  }

  /// 将现有媒体文件重新提交识别，不创建第二份文件节点。
  Future<void> reprocessFile(FileNode file) async {
    await _runAction(FileOperation.importMedia, () async {
      final repository = _repository;
      if (repository is! FileReprocessRepository) {
        throw UnsupportedError('reprocessFile');
      }
      await (repository as FileReprocessRepository).reprocessFile(file.id);
      notifyTaskSubmitted();
      await refreshFileNodesForCurrentSection();
    });
  }
}
