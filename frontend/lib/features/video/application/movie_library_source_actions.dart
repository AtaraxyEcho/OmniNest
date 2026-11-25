part of 'movie_controller.dart';

/// 批量扫描结果：成功/失败计数与最后一条错误摘要。
class ScanAllResult {
  const ScanAllResult({
    required this.success,
    required this.failed,
    this.lastError,
  });

  final int success;
  final int failed;
  final String? lastError;
}

extension VideoLibrarySourceReclassify on VideoLibrarySourceActions {
  Future<void> reclassify({
    required String sourceId,
    required VideoLibraryType libraryType,
  }) async {
    await _api.reclassifyLibrarySource(
      sourceId: sourceId,
      libraryType: libraryType,
    );
    ref.invalidate(videoLibrarySourcesProvider);
    ref.invalidate(latestMediaScanRunProvider(sourceId));
    ref.invalidate(movieDashboardProvider);
    ref.invalidate(movieCenterControllerProvider);
  }
}
