import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/features/video/application/movie_providers.dart';
import 'package:omninest/features/video/data/movie_api.dart';
import 'package:omninest/features/video/domain/movie_management_models.dart';
import 'package:omninest/features/video/domain/movie_playback_models.dart';

/// 详情页的元数据后端动作（重新探测 / 导出 NFO / 候选检索与预览 / 按选中候选刮削）。
///
/// 桌面与移动端详情页只负责交互与提示，端点与参数组装收敛在这里，避免页面直接依赖
/// `MovieApi` 的具体方法名；测试用接口替身锁定调用。
final movieDetailBackendActionsProvider = Provider<MovieDetailBackendActions>((
  ref,
) {
  return ApiMovieDetailBackendActions(ref.watch(movieApiProvider));
});

abstract interface class MovieDetailBackendActions {
  /// 同步执行 FFprobe 并回写媒体信息；失败由调用方展示错误。
  Future<void> reprobe(String videoItemId);

  /// 生成 NFO 内容并落盘为派生资产，返回导出结果供提示文案使用。
  Future<NfoExport> exportNfo(String videoItemId);

  /// 检索影片刮削候选，支持用户自定义关键词、年份与来源过滤。
  Future<List<VideoScrapeCandidate>> searchCandidates({
    required String fileNodeId,
    String? query,
    int? year,
    String? provider,
  });

  /// 经服务端出站代理拉取候选海报或剧照预览字节。
  Future<Uint8List?> fetchScrapeImagePreview(String imageUrl);

  /// 按用户在候选列表里选中的条目创建刮削任务（force 覆盖既有元数据）。
  Future<ScrapeTask> matchCandidate({
    required String fileNodeId,
    required String provider,
    required String externalId,
  });

  /// 复制外部存储视频到 OmniNest 受管存储（管理员原地晋升或成员另存到个人网盘）。
  Future<ScrapeTask> promoteExternalVideo(String videoItemId, {String? mode});
}

final class ApiMovieDetailBackendActions implements MovieDetailBackendActions {
  const ApiMovieDetailBackendActions(this._api);

  final MovieApi _api;

  @override
  Future<void> reprobe(String videoItemId) => _api.probeItem(videoItemId);

  @override
  Future<NfoExport> exportNfo(String videoItemId) =>
      _api.exportNfo(videoItemId);

  @override
  Future<List<VideoScrapeCandidate>> searchCandidates({
    required String fileNodeId,
    String? query,
    int? year,
    String? provider,
  }) {
    return _api.scrapeCandidates(
      fileNodeId,
      query: query,
      year: year,
      provider: provider,
    );
  }

  @override
  Future<Uint8List?> fetchScrapeImagePreview(String imageUrl) =>
      _api.fetchScrapeImagePreview(imageUrl);

  @override
  Future<ScrapeTask> matchCandidate({
    required String fileNodeId,
    required String provider,
    required String externalId,
  }) {
    return _api.createScrapeTask(
      fileNodeId: fileNodeId,
      force: true,
      provider: provider,
      externalId: externalId,
    );
  }

  @override
  Future<ScrapeTask> promoteExternalVideo(String videoItemId, {String? mode}) =>
      _api.promoteExternalVideo(videoItemId, mode: mode);
}

/// 剧集与转码的后端写操作入口，使表现层不直接依赖 `MovieApi`。
final movieSeriesBackendActionsProvider = Provider<MovieSeriesBackendActions>((
  ref,
) {
  return ApiMovieSeriesBackendActions(ref.watch(movieApiProvider));
});

abstract interface class MovieSeriesBackendActions {
  /// 为指定影片创建转码后台任务。
  Future<ScrapeTask> createTranscodeTask(String videoItemId);

  /// 触发剧集全部分集的批量媒体探测。
  Future<void> probeSeries(String seriesId);

  /// 导出剧集 `tvshow.nfo` 派生资产。
  Future<NfoExport> exportSeriesNfo(String seriesId);

  /// 检索剧集/番剧刮削候选，支持用户自定义关键词、年份与来源过滤。
  Future<List<VideoScrapeCandidate>> searchSeriesCandidates({
    required String seriesId,
    String? query,
    int? year,
    String? provider,
  });

  /// 经服务端出站代理拉取候选海报或剧照预览字节。
  Future<Uint8List?> fetchScrapeImagePreview(String imageUrl);

  /// 按选中的剧集刮削候选创建强制刮削任务。
  Future<ScrapeTask> matchSeriesCandidate({
    required String seriesId,
    required String provider,
    required String externalId,
  });
}

final class ApiMovieSeriesBackendActions implements MovieSeriesBackendActions {
  const ApiMovieSeriesBackendActions(this._api);

  final MovieApi _api;

  @override
  Future<ScrapeTask> createTranscodeTask(String videoItemId) =>
      _api.createTranscodeTask(videoItemId);

  @override
  Future<void> probeSeries(String seriesId) => _api.probeSeries(seriesId);

  @override
  Future<NfoExport> exportSeriesNfo(String seriesId) =>
      _api.exportSeriesNfo(seriesId);

  @override
  Future<List<VideoScrapeCandidate>> searchSeriesCandidates({
    required String seriesId,
    String? query,
    int? year,
    String? provider,
  }) {
    return _api.seriesScrapeCandidates(
      seriesId,
      query: query,
      year: year,
      provider: provider,
    );
  }

  @override
  Future<Uint8List?> fetchScrapeImagePreview(String imageUrl) =>
      _api.fetchScrapeImagePreview(imageUrl);

  @override
  Future<ScrapeTask> matchSeriesCandidate({
    required String seriesId,
    required String provider,
    required String externalId,
  }) {
    return _api.createSeriesScrapeTask(
      seriesId: seriesId,
      force: true,
      provider: provider,
      externalId: externalId,
    );
  }
}

/// 视频版本切换与悬停预览帧拉取应用层门面，隔离表现层对 `MovieApi` 的直接依赖。
final movieMediaPresentationActionsProvider =
    Provider<MovieMediaPresentationActions>((ref) {
      return MovieMediaPresentationActions(ref.watch(movieApiProvider));
    });

class MovieMediaPresentationActions {
  const MovieMediaPresentationActions(this._api);

  final MovieApi _api;

  Future<void> setDefaultVersion(String versionId) =>
      _api.setDefaultVersion(versionId);

  Future<VideoPreviewFrames> itemPreviewFrames(
    String videoItemId, {
    int count = 6,
  }) => _api.itemPreviewFrames(videoItemId, count: count);

  Future<VideoPreviewFrames> seriesPreviewFrames(
    String seriesId, {
    int count = 6,
  }) => _api.seriesPreviewFrames(seriesId, count: count);
}
