import 'package:omninest/features/video/domain/movie_library_models.dart';

/// 系列详情路由：用于剧集/动画选集；支持可选定位到分页、季与单集。
String movieSeriesDetailRoute(
  String seriesId, {
  String? tab,
  int? seasonNumber,
  String? episodeId,
}) {
  final query = <String, String>{
    if (tab != null && tab.isNotEmpty) 'tab': tab,
    if (seasonNumber != null) 'season': '$seasonNumber',
    if (episodeId != null && episodeId.isNotEmpty) 'episode': episodeId,
  };
  if (query.isEmpty) {
    return '/video/series/$seriesId';
  }
  return Uri(
    path: '/video/series/$seriesId',
    queryParameters: query,
  ).toString();
}

/// 影片播放路由。
String moviePlayRoute(String videoItemId, {bool fromStart = false}) =>
    '/video/$videoItemId/play${fromStart ? '?fromStart=1' : ''}';

/// 单片详情路由。
String movieItemDetailRoute(String videoItemId) => '/video/$videoItemId';

/// 按 id 字段拼详情路由（continue/history 等 DTO 场景）。
///
/// 分集（非空 [seriesId]）进剧集详情；否则进影片详情。
/// 传入 [focusEpisode] 或 [seasonNumber] 时直接定位到剧集分页与对应季/单集。
String movieDetailRouteFromIds({
  required String videoItemId,
  String? seriesId,
  String? tab,
  int? seasonNumber,
  bool focusEpisode = false,
}) {
  if (seriesId != null && seriesId.isNotEmpty) {
    return movieSeriesDetailRoute(
      seriesId,
      tab: focusEpisode ? (tab ?? 'episodes') : tab,
      seasonNumber: seasonNumber,
      episodeId: focusEpisode ? videoItemId : null,
    );
  }
  return movieItemDetailRoute(videoItemId);
}

/// 影视条目详情路由。
///
/// 分集（持有 [MovieVideoItem.seriesId]）进剧集详情以选择季/集；
/// 电影进影片详情。禁止用分集的 video item id 拼系列路由。
String movieDetailRoute(MovieVideoItem item) {
  return movieDetailRouteFromIds(videoItemId: item.id, seriesId: item.seriesId);
}
