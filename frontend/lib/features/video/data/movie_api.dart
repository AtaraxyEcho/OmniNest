import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:omninest/core/config/file_size_thresholds.dart';
import 'package:omninest/core/device/playback_device_identity.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/errors/envelope_guard.dart';
import 'package:omninest/core/network/api_client.dart';
import 'package:omninest/core/network/api_url_resolver.dart';
import 'package:omninest/core/network/capability_gate_interceptor.dart';
import 'package:omninest/core/network/retry_interceptor.dart';
import 'package:omninest/core/utils/text_file_decoder.dart';
import 'package:omninest/features/files/domain/file_upload_complete_result.dart';
import 'package:omninest/features/video/domain/movie_models.dart';
import 'package:omninest/features/tasks/domain/task_record.dart';

/// 影视数据访问的公共基类：响应解析与相对资源 URL 解析。
abstract class MovieApiBase {
  const MovieApiBase();

  ApiClient get apiClient;

  Map<String, dynamic> parseData(Map<String, dynamic>? body) {
    final envelope = parseEnvelope(body);
    final data = envelope['data'];
    if (data is! Map<String, dynamic>) {
      throw const AppException(code: 'INVALID_RESPONSE', message: '影视响应格式不正确');
    }
    return data;
  }

  List<Map<String, dynamic>> parseList(Map<String, dynamic>? body) {
    final data = parseEnvelope(body)['data'];
    if (data is! List) {
      throw const AppException(code: 'INVALID_RESPONSE', message: '影视列表格式不正确');
    }
    return data.whereType<Map<String, dynamic>>().toList();
  }

  Map<String, dynamic> parseEnvelope(Map<String, dynamic>? body) {
    if (body == null) {
      throw const AppException(code: 'EMPTY_RESPONSE', message: '服务端没有返回影视结果');
    }
    final code = body['code'];
    if (code != 200) {
      final errorName = body['errorName']?.toString();
      throw AppException(
        code: errorName ?? code?.toString() ?? 'MOVIE_ERROR',
        message: body['message']?.toString() ?? '影视操作失败',
        details: {
          if (errorName != null) 'errorName': errorName,
          if (code != null) 'code': code.toString(),
        },
      );
    }
    return body;
  }

  // ---- 相对资源 URL 解析 ----
  // 后端对本地媒体库等场景返回相对路径（/api/v1/...），Flutter 的 Image.network /
  // CachedNetworkImage 需要绝对地址，这里在 data 层统一解析为 API origin。

  String? _resolveApiUrl(String? url) {
    if (url == null || url.isEmpty) return url;
    return resolveServerApiUrl(apiClient.dio.options.baseUrl, url);
  }

  /// 演员头像：绝对地址直出；本地媒体相对路径走 API 解析，其余相对路径降级拼接 TMDB 图床。
  String? _resolveProfileImageUrl(String? url) {
    if (url == null || url.isEmpty) return url;
    final parsed = Uri.tryParse(url);
    if (parsed != null && parsed.hasScheme) return url;
    if (url.startsWith('/api/')) {
      return _resolveApiUrl(url);
    }
    if (url.startsWith('/')) {
      return 'https://image.tmdb.org/t/p/w185$url';
    }
    return url;
  }

  /// 影片/剧集条目的媒体字段（poster/backdrop/assets/演员/职员）统一解析。
  Map<String, dynamic> _resolveMediaJson(Map<String, dynamic> json) {
    final resolved = Map<String, dynamic>.from(json);
    resolved['posterUrl'] = _resolveApiUrl(json['posterUrl']?.toString());
    resolved['backdropUrl'] = _resolveApiUrl(json['backdropUrl']?.toString());
    final rawAssets = json['assets'];
    if (rawAssets is Map) {
      resolved['assets'] = rawAssets.map((key, value) {
        if (value is Map) {
          final asset = Map<String, dynamic>.from(value);
          asset['url'] = _resolveApiUrl(asset['url']?.toString());
          return MapEntry(key, asset);
        }
        return MapEntry(key, value);
      });
    }
    resolved['castMembers'] = _resolveMembers(json['castMembers']);
    resolved['crewMembers'] = _resolveMembers(json['crewMembers']);
    return resolved;
  }

  List<dynamic>? _resolveMembers(Object? raw) {
    if (raw is! List) return null;
    return raw.map((member) {
      if (member is Map) {
        final resolved = Map<String, dynamic>.from(member);
        resolved['profilePath'] = _resolveProfileImageUrl(
          resolved['profilePath']?.toString(),
        );
        return resolved;
      }
      return member;
    }).toList();
  }

  /// 仅含 posterUrl 的条目（继续观看、观看历史、季）。
  Map<String, dynamic> _resolvePosterJson(Map<String, dynamic> json) {
    final resolved = Map<String, dynamic>.from(json);
    resolved['posterUrl'] = _resolveApiUrl(json['posterUrl']?.toString());
    return resolved;
  }

  Map<String, dynamic> _resolveAssetJson(Map<String, dynamic> json) {
    final resolved = Map<String, dynamic>.from(json);
    resolved['url'] = _resolveApiUrl(json['url']?.toString());
    return resolved;
  }

  Map<String, dynamic> _resolveSeriesDetailJson(Map<String, dynamic> json) {
    final resolved = Map<String, dynamic>.from(json);
    final series = json['series'];
    if (series is Map) {
      resolved['series'] = _resolveMediaJson(Map<String, dynamic>.from(series));
    }
    resolved['cast'] = _resolveMembers(json['cast']);
    resolved['crew'] = _resolveMembers(json['crew']);
    final seasons = json['seasons'];
    if (seasons is List) {
      resolved['seasons'] =
          seasons.map((season) {
            if (season is Map) {
              return _resolvePosterJson(Map<String, dynamic>.from(season));
            }
            return season;
          }).toList();
    }
    return resolved;
  }

  Map<String, dynamic> _resolveSeasonDetailJson(Map<String, dynamic> json) {
    final resolved = Map<String, dynamic>.from(json);
    final season = json['season'];
    if (season is Map) {
      resolved['season'] = _resolvePosterJson(
        Map<String, dynamic>.from(season),
      );
    }
    final episodes = json['episodes'];
    if (episodes is List) {
      resolved['episodes'] =
          episodes.map((episode) {
            if (episode is Map) {
              return _resolveMediaJson(Map<String, dynamic>.from(episode));
            }
            return episode;
          }).toList();
    }
    return resolved;
  }

  MovieVideoItem _videoItemFromJson(Map<String, dynamic> json) =>
      MovieVideoItem.fromJson(_resolveMediaJson(json));

  MovieSeries _seriesFromJson(Map<String, dynamic> json) =>
      MovieSeries.fromJson(_resolveMediaJson(json));

  /// 首页摘要内部嵌有影片、继续观看与系列列表，需要一并解析媒体 URL。
  Map<String, dynamic> _resolveDashboardJson(Map<String, dynamic> json) {
    final resolved = Map<String, dynamic>.from(json);
    final recentlyAdded = json['recentlyAdded'];
    if (recentlyAdded is List) {
      resolved['recentlyAdded'] =
          recentlyAdded.map((item) {
            if (item is Map) {
              return _resolveMediaJson(Map<String, dynamic>.from(item));
            }
            return item;
          }).toList();
    }
    final continueWatching = json['continueWatching'];
    if (continueWatching is List) {
      resolved['continueWatching'] =
          continueWatching.map((item) {
            if (item is Map) {
              return _resolvePosterJson(Map<String, dynamic>.from(item));
            }
            return item;
          }).toList();
    }
    final series = json['series'];
    if (series is List) {
      resolved['series'] =
          series.map((item) {
            if (item is Map) {
              return _resolveMediaJson(Map<String, dynamic>.from(item));
            }
            return item;
          }).toList();
    }
    return resolved;
  }
}

/// 影视数据访问入口。各资源域方法按 part 拆分，调用方仍只依赖本类。
class MovieApi extends MovieApiBase
    with MovieApiCatalog, MovieApiLibrary, MovieApiPlayback, MovieApiUpload {
  const MovieApi(this.apiClient);

  @override
  final ApiClient apiClient;
}

/// 目录、收藏与详情读取。
mixin MovieApiCatalog on MovieApiBase {
  Future<MovieDashboard> dashboard() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/dashboard',
    );
    return MovieDashboard.fromJson(
      _resolveDashboardJson(parseData(response.data)),
    );
  }

  /// 分页获取视频库。
  ///
  /// [keyword] 为标题关键词，检索在数据侧覆盖全库；空白等同不传。
  Future<MediaPage<MovieVideoItem>> libraryPage({
    String mediaType = 'MOVIE',
    String? metadataStatus,
    String? keyword,
    int page = 0,
    int size = 36,
    String sort = 'updatedAt,desc',
  }) async {
    final trimmedKeyword = keyword?.trim();
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/library/page',
      queryParameters: {
        'mediaType': mediaType,
        if (metadataStatus != null) 'metadataStatus': metadataStatus,
        if (trimmedKeyword != null && trimmedKeyword.isNotEmpty)
          'q': trimmedKeyword,
        'page': page,
        'size': size,
        'sort': sort,
      },
    );
    return MediaPage.fromJson(parseData(response.data), _videoItemFromJson);
  }

  Future<List<MovieVideoItem>> recent({int days = 30}) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/recent',
      queryParameters: {'days': days},
    );
    return parseList(response.data).map(_videoItemFromJson).toList();
  }

  Future<List<MovieVideoItem>> seriesEpisodes(String seriesId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/series/$seriesId/episodes',
    );
    return parseList(response.data).map(_videoItemFromJson).toList();
  }

  Future<List<MovieVideoItem>> favorites() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/favorites',
    );
    return parseList(response.data).map(_videoItemFromJson).toList();
  }

  /// 分页获取收藏视频：滚动加载消费，按收藏时间倒序。
  Future<MediaPage<MovieVideoItem>> favoritesPage({
    int page = 0,
    int size = 50,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/favorites/page',
      queryParameters: {'page': page, 'size': size},
    );
    return MediaPage.fromJson(parseData(response.data), _videoItemFromJson);
  }

  Future<List<MovieSeries>> favoriteSeries() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/favorites/series',
    );
    return parseList(response.data).map(_seriesFromJson).toList();
  }

  /// 分页获取收藏系列：滚动加载消费，按收藏时间倒序。
  Future<MediaPage<MovieSeries>> favoriteSeriesPage({
    int page = 0,
    int size = 50,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/favorites/series/page',
      queryParameters: {'page': page, 'size': size},
    );
    return MediaPage.fromJson(parseData(response.data), _seriesFromJson);
  }

  Future<MovieSeries> updateSeriesMetadata({
    required String seriesId,
    required String title,
    String? overview,
    String? seriesType,
    DateTime? firstAirDate,
    double? rating,
    List<String>? genres,
    List<String>? cast,
    String? runtime,
    String? posterUrl,
    String? posterFileId,
    bool clearPoster = false,
    bool restoreOriginal = false,
  }) async {
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/admin/video/series/$seriesId/metadata',
      data: {
        'title': title,
        'overview': overview,
        'seriesType': seriesType,
        'firstAirDate':
            firstAirDate == null
                ? null
                : '${firstAirDate.year.toString().padLeft(4, '0')}-'
                    '${firstAirDate.month.toString().padLeft(2, '0')}-'
                    '${firstAirDate.day.toString().padLeft(2, '0')}',
        'rating': rating,
        'genres': genres,
        'cast': cast,
        'runtime': runtime,
        'posterUrl': posterUrl,
        'posterFileId': posterFileId,
        if (clearPoster) 'clearPoster': true,
        if (restoreOriginal) 'restoreOriginal': true,
      }..removeWhere((_, value) => value == null),
    );
    return _seriesFromJson(parseData(response.data));
  }

  /// 上传本地影视海报，返回派生资产文件节点 ID。
  Future<String> uploadPoster({
    required List<int> bytes,
    required String fileName,
  }) async {
    final formData = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: fileName),
    });
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/posters',
      data: formData,
    );
    final data = parseData(response.data);
    return data['fileNodeId'] as String;
  }

  Future<List<MovieCollection>> collections() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/collections',
    );
    return parseList(response.data).map(MovieCollection.fromJson).toList();
  }

  Future<List<MovieTask>> tasks({String? type}) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/tasks',
      queryParameters: {if (type != null) 'type': type},
    );
    return parseList(response.data).map(MovieTask.fromJson).toList();
  }

  Future<MovieVideoItem> detail(String videoItemId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/items/$videoItemId',
    );
    return _videoItemFromJson(parseData(response.data));
  }

  Future<List<MovieVideoItem>> versions(String videoItemId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/items/$videoItemId/versions',
    );
    return parseList(response.data).map(_videoItemFromJson).toList();
  }

  Future<MovieFiles> files(String videoItemId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/items/$videoItemId/files',
    );
    return MovieFiles.fromJson(parseData(response.data));
  }

  /// 将指定原始视频版本持久化设为默认播放版本，返回刷新后的文件清单。
  Future<MovieFiles> setDefaultVersion(String videoItemId) async {
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/video/items/$videoItemId/default-version',
    );
    return MovieFiles.fromJson(parseData(response.data));
  }

  Future<TaskSubmission> deleteItem(
    String videoItemId, {
    bool cascade = false,
  }) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/video/items/$videoItemId',
      queryParameters: {'cascade': cascade},
    );
    return TaskSubmission.fromJson(parseData(response.data));
  }

  Future<MovieVideoItem> updateMetadata({
    required String videoItemId,
    required String title,
    String? originalTitle,
    DateTime? releaseDate,
    String? overview,
    String? posterFileId,
    String? backdropFileId,
    int? runtimeSeconds,
    List<String>? genres,
    double? rating,
    List<String>? cast,
    String? posterUrl,
    String metadataStatus = 'MANUAL',
    bool restoreOriginal = false,
    bool clearRuntime = false,
    bool clearPoster = false,
  }) async {
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/admin/video/items/$videoItemId/metadata',
      data: {
        'title': title,
        'originalTitle': originalTitle,
        'releaseDate': releaseDate?.toIso8601String().split('T').first,
        'overview': overview,
        'posterFileId': posterFileId,
        'backdropFileId': backdropFileId,
        'runtimeSeconds': runtimeSeconds,
        'genres': genres,
        'rating': rating,
        'cast': cast,
        'posterUrl': posterUrl,
        'metadataStatus': metadataStatus,
        'restoreOriginal': restoreOriginal,
        'clearRuntime': clearRuntime,
        'clearPoster': clearPoster,
      },
    );
    return _videoItemFromJson(parseData(response.data));
  }

  Future<List<VideoScrapeCandidate>> scrapeCandidates(
    String fileNodeId, {
    String? query,
    int? year,
    String? provider,
  }) async {
    final trimmedQuery = query?.trim();
    final trimmedProvider = provider?.trim();
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/scrape/candidates',
      queryParameters: {
        'fileNodeId': fileNodeId,
        if (trimmedQuery != null && trimmedQuery.isNotEmpty)
          'query': trimmedQuery,
        if (year != null) 'year': year,
        if (trimmedProvider != null && trimmedProvider.isNotEmpty)
          'provider': trimmedProvider,
      },
      // 候选接口是幂等只读请求，5xx/超时重试会把 25s 预算放大成 ~75s；后端已在 18s 内返回结构化错误。
      options: Options(
        receiveTimeout: const Duration(seconds: 25),
        extra: const {skipServerErrorRetryKey: true},
      ),
    );
    return parseList(response.data).map(VideoScrapeCandidate.fromJson).toList();
  }

  /// 经服务端出站代理拉取影视刮削候选远程海报或剧照预览字节。
  Future<Uint8List?> fetchScrapeImagePreview(String imageUrl) async {
    final trimmed = imageUrl.trim();
    if (trimmed.isEmpty) return null;
    final response = await apiClient.dio.get<List<int>>(
      '/video/scrape/image-preview',
      queryParameters: {'url': trimmed},
      options: Options(
        responseType: ResponseType.bytes,
        validateStatus: (status) => status == 200 || status == 404,
      ),
    );
    if (response.statusCode != 200) {
      return null;
    }
    final data = response.data;
    if (data == null || data.isEmpty) {
      return null;
    }
    return data is Uint8List ? data : Uint8List.fromList(data);
  }

  /// 创建刮削任务；传入 [provider] 与 [externalId] 时按用户选中的候选刮削。
  Future<ScrapeTask> createScrapeTask({
    required String fileNodeId,
    bool force = false,
    String? provider,
    String? externalId,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/scrape/tasks',
      data: {
        'fileNodeId': fileNodeId,
        'force': force,
        if (provider != null && provider.isNotEmpty) 'provider': provider,
        if (externalId != null && externalId.isNotEmpty)
          'externalId': externalId,
      },
    );
    return ScrapeTask.fromJson(parseData(response.data));
  }

  Future<void> probeItem(String videoItemId) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/items/$videoItemId/probe',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '探测视频信息失败');
  }

  /// 收藏 / 取消收藏（用户主动写）：无能力时抛 FORBIDDEN，禁止假成功。
  Future<MovieFavoriteState> favorite({
    required String videoItemId,
    required bool favorite,
  }) async {
    apiClient.requirePermission(activityWritePermission);
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/video/items/$videoItemId/favorite',
      queryParameters: {'favorite': favorite},
    );
    return MovieFavoriteState.fromJson(parseData(response.data));
  }

  Future<MovieFavoriteState> favoriteStatus(String videoItemId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/items/$videoItemId/favorite/status',
    );
    return MovieFavoriteState.fromJson(parseData(response.data));
  }

  Future<List<MovieVideoItem>> watchlistItems() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/watchlist',
    );
    return parseList(response.data).map(_videoItemFromJson).toList();
  }

  Future<MovieWatchlistState> watchlistStatus(String videoItemId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/items/$videoItemId/watchlist/status',
    );
    return MovieWatchlistState.fromJson(parseData(response.data));
  }

  Future<MovieWatchlistState> setWatchlist({
    required String videoItemId,
    required bool watchlisted,
  }) async {
    apiClient.requirePermission(activityWritePermission);
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/video/items/$videoItemId/watchlist',
      queryParameters: {'watchlisted': watchlisted},
    );
    return MovieWatchlistState.fromJson(parseData(response.data));
  }

  Future<MovieCollection> createCollection({
    required String name,
    String? description,
    String? coverFileId,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/collections',
      data: {
        'name': name,
        'description': description,
        'coverFileId': coverFileId,
      },
    );
    return MovieCollection.fromJson(parseData(response.data));
  }

  Future<List<MovieVideoItem>> collectionItems(String collectionId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/collections/$collectionId/items',
    );
    return parseList(response.data).map(_videoItemFromJson).toList();
  }

  Future<void> addCollectionItem({
    required String collectionId,
    required String videoItemId,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/collections/$collectionId/items',
      data: {'videoItemId': videoItemId},
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '添加到合集失败');
  }

  Future<void> removeCollectionItem({
    required String collectionId,
    required String videoItemId,
  }) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/video/collections/$collectionId/items/$videoItemId',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '从合集移除失败');
  }

  Future<void> deleteCollection(String collectionId) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/video/collections/$collectionId',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '删除合集失败');
  }

  Future<ScrapeTask> createTranscodeTask(
    String videoItemId, {
    bool audioOnly = false,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/items/${Uri.encodeComponent(videoItemId)}/transcode/tasks',
      queryParameters: {'audioOnly': audioOnly},
    );
    return ScrapeTask.fromJson(parseData(response.data));
  }

  /// 复制外部视频到 OmniNest 受管存储（管理员原地晋升或普通成员另存到个人网盘）。
  Future<ScrapeTask> promoteExternalVideo(
    String videoItemId, {
    String? mode,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/items/${Uri.encodeComponent(videoItemId)}/promote',
      queryParameters: {if (mode != null && mode.isNotEmpty) 'mode': mode},
    );
    return ScrapeTask.fromJson(parseData(response.data));
  }

  Future<ScrapeTask> scanLibrary({
    String? rootFolderId,
    bool incremental = true,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/scan/tasks',
      data: {'rootFolderId': rootFolderId, 'incremental': incremental},
    );
    return ScrapeTask.fromJson(parseData(response.data));
  }

  Future<List<MovieSeries>> seriesByType({String seriesType = 'TV'}) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/series/by-type',
      queryParameters: {'seriesType': seriesType},
    );
    return parseList(response.data).map(_seriesFromJson).toList();
  }

  /// 按类型分页获取系列：滚动加载与全库关键词检索共用，按更新时间倒序。
  Future<MediaPage<MovieSeries>> seriesByTypePage({
    String seriesType = 'TV',
    String? keyword,
    int page = 0,
    int size = 50,
  }) async {
    final trimmedKeyword = keyword?.trim();
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/series/by-type/page',
      queryParameters: {
        'seriesType': seriesType,
        if (trimmedKeyword != null && trimmedKeyword.isNotEmpty)
          'q': trimmedKeyword,
        'page': page,
        'size': size,
      },
    );
    return MediaPage.fromJson(parseData(response.data), _seriesFromJson);
  }

  Future<MovieSeriesDetail> seriesDetail(String seriesId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/series/$seriesId',
    );
    return MovieSeriesDetail.fromJson(
      _resolveSeriesDetailJson(parseData(response.data)),
    );
  }

  Future<MovieSeasonDetail> seasonDetail(
    String seriesId,
    int seasonNumber,
  ) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/series/$seriesId/seasons/$seasonNumber',
    );
    return MovieSeasonDetail.fromJson(
      _resolveSeasonDetailJson(parseData(response.data)),
    );
  }

  Future<List<MovieContentAsset>> itemAssets(String itemId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/items/$itemId/assets',
    );
    return parseList(response.data)
        .map((json) => MovieContentAsset.fromJson(_resolveAssetJson(json)))
        .toList();
  }

  Future<bool> seriesFavoriteStatus(String seriesId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/series/$seriesId/favorite/status',
    );
    final data = parseData(response.data);
    return data['favorite'] == true;
  }

  /// 幂等设定剧集收藏（用户主动写）：无能力时抛 FORBIDDEN。
  ///
  /// 目标状态显式传入，弱网重传不会把"收藏"翻成"取消收藏"。
  Future<void> setSeriesFavorite(
    String seriesId, {
    required bool favorite,
  }) async {
    apiClient.requirePermission(activityWritePermission);
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/series/$seriesId/favorite',
      queryParameters: {'favorite': favorite},
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '收藏剧集失败');
  }

  Future<List<VideoScrapeCandidate>> seriesScrapeCandidates(
    String seriesId, {
    String? query,
    int? year,
    String? provider,
  }) async {
    final trimmedQuery = query?.trim();
    final trimmedProvider = provider?.trim();
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/series/${Uri.encodeComponent(seriesId)}/scrape/candidates',
      queryParameters: {
        if (trimmedQuery != null && trimmedQuery.isNotEmpty)
          'query': trimmedQuery,
        if (year != null) 'year': year,
        if (trimmedProvider != null && trimmedProvider.isNotEmpty)
          'provider': trimmedProvider,
      },
      options: Options(
        receiveTimeout: const Duration(seconds: 25),
        extra: const {skipServerErrorRetryKey: true},
      ),
    );
    return parseList(response.data).map(VideoScrapeCandidate.fromJson).toList();
  }

  Future<ScrapeTask> createSeriesScrapeTask({
    required String seriesId,
    bool force = false,
    String? provider,
    String? externalId,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/series/${Uri.encodeComponent(seriesId)}/scrape/tasks',
      data: {
        'force': force,
        if (provider != null && provider.isNotEmpty) 'provider': provider,
        if (externalId != null && externalId.isNotEmpty)
          'externalId': externalId,
      },
    );
    return ScrapeTask.fromJson(parseData(response.data));
  }

  Future<void> probeSeries(String seriesId) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/series/${Uri.encodeComponent(seriesId)}/probe',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '探测剧集信息失败');
  }

  Future<NfoExport> seriesNfoPreview(String seriesId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/series/${Uri.encodeComponent(seriesId)}/nfo',
    );
    return NfoExport.fromJson(parseData(response.data));
  }

  Future<NfoExport> exportSeriesNfo(
    String seriesId, {
    bool includeEpisodes = false,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/series/${Uri.encodeComponent(seriesId)}/nfo',
      queryParameters: {if (includeEpisodes) 'includeEpisodes': true},
    );
    return NfoExport.fromJson(parseData(response.data));
  }
}

/// 影视库来源、挂载与扫描运行。
mixin MovieApiLibrary on MovieApiBase {
  Future<List<VideoStorageLocation>> accessibleStorageLocations() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/storage/locations/accessible',
    );
    return parseList(response.data).map(VideoStorageLocation.fromJson).toList();
  }

  Future<List<VideoLibrarySource>> librarySources() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/library-sources',
    );
    return parseList(response.data).map(VideoLibrarySource.fromJson).toList();
  }

  Future<MediaLibraryAccessSettings> libraryAccess(String sourceId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/library-sources/${Uri.encodeComponent(sourceId)}/access',
    );
    return MediaLibraryAccessSettings.fromJson(parseData(response.data));
  }

  Future<MediaLibraryAccessSettings> updateLibraryAccess({
    required String sourceId,
    required MediaLibraryVisibility visibility,
    required Set<String> userIds,
    required int expectedVersion,
  }) async {
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/video/library-sources/${Uri.encodeComponent(sourceId)}/access',
      data: {
        'visibilityType': visibility.apiValue,
        'userIds': userIds.toList()..sort(),
        'expectedVersion': expectedVersion,
      },
    );
    return MediaLibraryAccessSettings.fromJson(parseData(response.data));
  }

  Future<MediaPage<MediaLibraryUserCandidate>> libraryAccessUsers({
    String? query,
    int page = 0,
    int size = 50,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/library-access/users',
      queryParameters: {
        if (query != null && query.trim().isNotEmpty) 'query': query.trim(),
        'page': page,
        'size': size,
      },
    );
    return MediaPage.fromJson(
      parseData(response.data),
      MediaLibraryUserCandidate.fromJson,
    );
  }

  Future<MediaPage<VideoStorageDirectory>> storageDirectories({
    required String locationId,
    String? parent,
    int page = 0,
    int size = 100,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/storage/locations/${Uri.encodeComponent(locationId)}/directories',
      queryParameters: {
        if (parent != null) 'parent': parent,
        'page': page,
        'size': size,
      },
    );
    return MediaPage.fromJson(
      parseData(response.data),
      VideoStorageDirectory.fromJson,
    );
  }

  Future<List<VideoTrustedMount>> trustedMounts() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/admin/storage/mounts',
    );
    final data = parseEnvelope(response.data)['data'];
    return data is List
        ? data
            .whereType<Map<String, dynamic>>()
            .map(VideoTrustedMount.fromJson)
            .toList()
        : <VideoTrustedMount>[];
  }

  Future<MediaPage<VideoStorageDirectory>> trustedMountDirectories({
    required String mountKey,
    String? parent,
    int page = 0,
    int size = 100,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/admin/storage/mounts/${Uri.encodeComponent(mountKey)}/directories',
      queryParameters: {
        if (parent != null) 'parent': parent,
        'page': page,
        'size': size,
      },
    );
    return MediaPage.fromJson(
      parseData(response.data),
      VideoStorageDirectory.fromJson,
    );
  }

  Future<List<VideoLibrarySource>> provisionMountLibrary({
    required String mountKey,
    required bool enabled,
    required bool autoImport,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/library-sources/mount-provision',
      data: {
        'mountKey': mountKey,
        'enabled': enabled,
        'autoImport': autoImport,
      },
    );
    final data = parseData(response.data);
    final rawSources = data['sources'];
    return rawSources is List
        ? rawSources
            .whereType<Map<String, dynamic>>()
            .map(VideoLibrarySource.fromJson)
            .toList()
        : const <VideoLibrarySource>[];
  }

  Future<VideoLibrarySource> createLibrarySource({
    required String name,
    String? storageLocationId,
    String? mountKey,
    required String relativeRoot,
    required VideoLibraryType libraryType,
    String? importPolicy,
    bool enabled = true,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/library-sources',
      data: {
        'name': name,
        if (storageLocationId != null) 'storageLocationId': storageLocationId,
        if (mountKey != null) 'mountKey': mountKey,
        'relativeRoot': relativeRoot,
        'libraryType': libraryType.apiValue,
        'importPolicy': importPolicy ?? 'MANUAL_REVIEW',
        'enabled': enabled,
      },
    );
    return VideoLibrarySource.fromJson(parseData(response.data));
  }

  Future<VideoLibrarySource> updateLibrarySource({
    required String sourceId,
    required String name,
    required String relativeRoot,
    required VideoLibraryType libraryType,
    required bool enabled,
    String? importPolicy,
  }) async {
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/video/library-sources/${Uri.encodeComponent(sourceId)}',
      data: {
        'name': name,
        'relativeRoot': relativeRoot,
        'libraryType': libraryType.apiValue,
        'importPolicy': importPolicy ?? 'MANUAL_REVIEW',
        'enabled': enabled,
      },
    );
    return VideoLibrarySource.fromJson(parseData(response.data));
  }

  Future<void> deleteLibrarySource(String sourceId) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/video/library-sources/${Uri.encodeComponent(sourceId)}',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '删除视频库源失败');
  }

  Future<ScrapeTask> scanLibrarySource(String sourceId) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/library-sources/${Uri.encodeComponent(sourceId)}/scan/tasks',
    );
    return ScrapeTask.fromJson(parseData(response.data));
  }

  Future<ScrapeTask> discoverLibrarySource(String sourceId) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/library-sources/${Uri.encodeComponent(sourceId)}/discovery/tasks',
    );
    return ScrapeTask.fromJson(parseData(response.data));
  }

  Future<MediaScanRun?> latestMediaScanRun(String sourceId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/library-sources/${Uri.encodeComponent(sourceId)}/scan-runs/latest',
    );
    final data = parseEnvelope(response.data)['data'];
    return data is Map<String, dynamic> ? MediaScanRun.fromJson(data) : null;
  }

  Future<MediaScanRun> mediaScanRun(String runId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/scan-runs/${Uri.encodeComponent(runId)}',
    );
    return MediaScanRun.fromJson(parseData(response.data));
  }

  Future<Map<String, dynamic>> reclassifyLibrarySource({
    required String sourceId,
    required VideoLibraryType libraryType,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/library-sources/${Uri.encodeComponent(sourceId)}/reclassify',
      data: {'libraryType': libraryType.apiValue},
    );
    final envelope = parseEnvelope(response.data);
    final data = envelope['data'];
    return data is Map<String, dynamic> ? data : const <String, dynamic>{};
  }

  Future<MediaPage<MediaScanTreeNode>> mediaScanTree({
    required String runId,
    String? parentNodeId,
    String scope = 'PENDING',
    int page = 0,
    int size = 100,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/scan-runs/${Uri.encodeComponent(runId)}/tree',
      queryParameters: {
        if (parentNodeId != null) 'parentNodeId': parentNodeId,
        'scope': scope,
        'page': page,
        'size': size,
      },
    );
    return MediaPage.fromJson(
      parseData(response.data),
      MediaScanTreeNode.fromJson,
    );
  }

  Future<MediaSelectionSummary> updateMediaSelection({
    required String runId,
    required String nodeId,
    required bool selected,
    required int expectedRevision,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/scan-runs/${Uri.encodeComponent(runId)}/selection-rules',
      data: {
        'nodeId': nodeId,
        'selected': selected,
        'expectedRevision': expectedRevision,
      },
    );
    return MediaSelectionSummary.fromJson(parseData(response.data));
  }

  Future<MediaSelectionSummary> mediaSelectionSummary(String runId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/scan-runs/${Uri.encodeComponent(runId)}/selection-summary',
    );
    return MediaSelectionSummary.fromJson(parseData(response.data));
  }

  Future<ScrapeTask> applyMediaSelection({
    required String runId,
    required int expectedRevision,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/scan-runs/${Uri.encodeComponent(runId)}/apply/tasks',
      data: {'expectedRevision': expectedRevision},
    );
    return ScrapeTask.fromJson(parseData(response.data));
  }

  Future<MediaScanRun> pauseMediaScanRun(String runId) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/scan-runs/${Uri.encodeComponent(runId)}/pause',
    );
    return MediaScanRun.fromJson(parseData(response.data));
  }

  Future<MediaScanRun> cancelMediaScanRun(String runId) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/scan-runs/${Uri.encodeComponent(runId)}/cancel',
    );
    return MediaScanRun.fromJson(parseData(response.data));
  }

  Future<NfoExport> nfoPreview(String videoItemId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/items/${Uri.encodeComponent(videoItemId)}/nfo',
    );
    return NfoExport.fromJson(parseData(response.data));
  }

  Future<NfoExport> exportNfo(String videoItemId) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/items/${Uri.encodeComponent(videoItemId)}/nfo',
    );
    return NfoExport.fromJson(parseData(response.data));
  }
}

const int _subtitleMaxBytes = FileSizeThresholds.subtitleMaxBytes;

/// 播放进度、观看历史与字幕。
mixin MovieApiPlayback on MovieApiBase {
  Future<List<MovieContinueWatching>> continueWatching() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/continue',
    );
    return parseList(response.data)
        .map((json) => MovieContinueWatching.fromJson(_resolvePosterJson(json)))
        .toList();
  }

  Future<List<MovieWatchHistory>> history() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/history',
    );
    return parseList(response.data)
        .map((json) => MovieWatchHistory.fromJson(_resolvePosterJson(json)))
        .toList();
  }

  /// 只查询单条视频的观看记录；没有记录时返回 null。
  Future<MovieWatchHistory?> itemHistory(String videoItemId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/history/item/$videoItemId',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '加载观看历史失败');
    final data = response.data?['data'];
    if (data is! Map<String, dynamic>) {
      return null;
    }
    return MovieWatchHistory.fromJson(_resolvePosterJson(data));
  }

  /// 只查询某个系列下的观看历史，按播放时间倒序。
  Future<List<MovieWatchHistory>> seriesHistory(String seriesId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/history/series/$seriesId',
    );
    return parseList(response.data)
        .map((json) => MovieWatchHistory.fromJson(_resolvePosterJson(json)))
        .toList();
  }

  /// 分页获取观看历史：滚动加载消费，按播放时间倒序。
  Future<MediaPage<MovieWatchHistory>> historyPage({
    int page = 0,
    int size = 50,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/history/page',
      queryParameters: {'page': page, 'size': size},
    );
    return MediaPage.fromJson(
      parseData(response.data),
      (json) => MovieWatchHistory.fromJson(_resolvePosterJson(json)),
    );
  }

  /// 删除指定观看历史（用户主动写）：无能力时抛 FORBIDDEN，禁止假成功。
  Future<void> deleteHistoryItem(String historyId) async {
    apiClient.requirePermission(activityWritePermission);
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/video/history/$historyId',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '删除观看历史失败');
  }

  /// 清空观看历史（用户主动写）：无能力时抛 FORBIDDEN。
  Future<void> clearHistory() async {
    apiClient.requirePermission(activityWritePermission);
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/video/history',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '清空观看历史失败');
  }

  /// 批量设定整部剧集或指定单季的已看状态（单请求事务落库，替代逐集 N 次写入）。
  Future<int> setSeriesWatched({
    required String seriesId,
    int? seasonNumber,
    required bool watched,
  }) async {
    apiClient.requirePermission(activityWritePermission);
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/video/series/$seriesId/watched',
      queryParameters: <String, dynamic>{
        'watched': watched,
        if (seasonNumber != null) 'seasonNumber': seasonNumber,
      },
    );
    final data = parseData(response.data);
    return (data['updatedCount'] as num?)?.toInt() ?? 0;
  }

  Future<PlaybackPlan> playbackPlan(String videoItemId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/items/$videoItemId/playback',
    );
    final raw = parseData(response.data);
    final resolved = Map<String, dynamic>.from(raw);
    final rawUrl = raw['url']?.toString();
    if (rawUrl != null && rawUrl.isNotEmpty) {
      resolved['url'] = _resolveApiUrl(rawUrl) ?? rawUrl;
    }
    final rawStreamUrl = raw['streamUrl']?.toString();
    if (rawStreamUrl != null && rawStreamUrl.isNotEmpty) {
      resolved['streamUrl'] = _resolveApiUrl(rawStreamUrl) ?? rawStreamUrl;
    }
    resolved['previewFrameUrlTemplate'] = _resolveApiUrl(
      raw['previewFrameUrlTemplate']?.toString(),
    );
    final rawSubtitles = raw['subtitles'];
    if (rawSubtitles is List) {
      resolved['subtitles'] =
          rawSubtitles
              .whereType<Map<String, dynamic>>()
              .map(_resolveSubtitleJson)
              .toList();
    }
    return PlaybackPlan.fromJson(resolved);
  }

  /// 获取视频或剧集悬停关键帧清单；frame 地址统一经 _resolveApiUrl 处理以兼容子路径部署。
  Future<VideoPreviewFrames> itemPreviewFrames(
    String videoItemId, {
    int count = 6,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/items/$videoItemId/preview-frames',
      queryParameters: {'count': count},
    );
    return _resolvePreviewFramesJson(parseData(response.data));
  }

  Future<VideoPreviewFrames> seriesPreviewFrames(
    String seriesId, {
    int count = 6,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/series/$seriesId/preview-frames',
      queryParameters: {'count': count},
    );
    return _resolvePreviewFramesJson(parseData(response.data));
  }

  VideoPreviewFrames _resolvePreviewFramesJson(Map<String, dynamic> raw) {
    final resolved = Map<String, dynamic>.from(raw);
    resolved['frameUrlTemplate'] =
        _resolveApiUrl(raw['frameUrlTemplate']?.toString()) ?? '';
    final clipUrl = raw['previewClipUrl']?.toString();
    if (clipUrl != null && clipUrl.isNotEmpty) {
      resolved['previewClipUrl'] = _resolveApiUrl(clipUrl);
    }
    final frames = raw['frames'];
    if (frames is List) {
      resolved['frames'] =
          frames.whereType<Map<String, dynamic>>().map((frame) {
            final item = Map<String, dynamic>.from(frame);
            item['url'] = _resolveApiUrl(frame['url']?.toString()) ?? '';
            return item;
          }).toList();
    }
    return VideoPreviewFrames.fromJson(resolved);
  }

  /// 更新播放进度（自动写回）。
  ///
  /// 无 `activity:write` 时静默 no-op：不发网络、不抛异常，调用方
  /// （进度同步服务 / 播放页）按成功处理。
  Future<void> updateProgress({
    required String videoItemId,
    required int positionSeconds,
    required int durationSeconds,
    bool completed = false,
    bool requireWritePermission = false,
  }) async {
    if (requireWritePermission) {
      apiClient.requirePermission(activityWritePermission);
    } else if (!apiClient.hasPermission(activityWritePermission)) {
      return;
    }
    final deviceId = await PlaybackDeviceIdentity.getOrCreate();
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/video/items/$videoItemId/progress',
      data: {
        'positionSeconds': positionSeconds,
        'durationSeconds': durationSeconds,
        'completed': completed,
        'clientUpdatedAt': DateTime.now().toUtc().toIso8601String(),
        'deviceId': deviceId,
      },
    );
    parseEnvelope(response.data);
  }

  /// 读取有界字幕文本。
  Future<String> loadSubtitle(String url) async {
    final resolvedUrl = _resolveApiUrl(url) ?? url;
    final response = await apiClient.dio.get<ResponseBody>(
      resolvedUrl,
      options: Options(
        responseType: ResponseType.stream,
        headers: {'Range': 'bytes=0-${_subtitleMaxBytes - 1}'},
        validateStatus: (status) => status == 200 || status == 206,
        // 外挂字幕通常是对象存储预签名地址，不能把 Bearer JWT 和历史请求头带过去。
        extra:
            Uri.tryParse(resolvedUrl)?.hasAuthority == true
                ? const {ApiClient.skipAuthorizationKey: true}
                : null,
      ),
    );
    final body = response.data;
    if (body == null) {
      return '';
    }
    final bytes = BytesBuilder(copy: false);
    var remaining = _subtitleMaxBytes;
    await for (final chunk in body.stream) {
      if (remaining <= 0) {
        break;
      }
      if (chunk.length <= remaining) {
        bytes.add(chunk);
        remaining -= chunk.length;
      } else {
        bytes.add(chunk.sublist(0, remaining));
        remaining = 0;
      }
    }
    return decodeTextFileBytes(bytes.takeBytes());
  }

  Future<List<SubtitleTrack>> listSubtitles(String videoItemId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/video/items/$videoItemId/subtitles',
    );
    return parseList(
      response.data,
    ).map(_resolveSubtitleJson).map(SubtitleTrack.fromJson).toList();
  }

  Future<SubtitleTrack> uploadSubtitle({
    required String videoItemId,
    required String fileNodeId,
    required String language,
    required String label,
    String kind = 'SUBTITLE',
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/video/items/$videoItemId/subtitles',
      data: {
        'fileNodeId': fileNodeId,
        'language': language,
        'label': label,
        'kind': kind,
      },
    );
    return SubtitleTrack.fromJson(
      _resolveSubtitleJson(parseData(response.data)),
    );
  }

  Future<SubtitleTrack> updateSubtitle({
    required String subtitleId,
    String? language,
    String? label,
    String? kind,
  }) async {
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/video/subtitles/$subtitleId',
      data: {
        if (language != null) 'language': language,
        if (label != null) 'label': label,
        if (kind != null) 'kind': kind,
      },
    );
    return SubtitleTrack.fromJson(
      _resolveSubtitleJson(parseData(response.data)),
    );
  }

  Map<String, dynamic> _resolveSubtitleJson(Map<String, dynamic> raw) {
    final resolved = Map<String, dynamic>.from(raw);
    final rawUrl = raw['url']?.toString();
    if (rawUrl != null && rawUrl.isNotEmpty) {
      resolved['url'] = _resolveApiUrl(rawUrl) ?? rawUrl;
    }
    return resolved;
  }

  Future<void> deleteSubtitle(String subtitleId) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/video/subtitles/$subtitleId',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '删除字幕失败');
  }
}

/// 上传会话与预签名写入。
mixin MovieApiUpload on MovieApiBase {
  Future<UploadSession> createUploadSession({
    required String fileName,
    required int sizeBytes,
    String? mimeType,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/uploads/sessions',
      data: {
        'fileName': fileName,
        'sizeBytes': sizeBytes,
        if (mimeType != null) 'mimeType': mimeType,
      },
    );
    return UploadSession.fromJson(parseData(response.data));
  }

  Future<void> uploadToPresignedUrl({
    required String presignedUrl,
    required Uint8List bytes,
    String? mimeType,
  }) async {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(minutes: 10),
        receiveTimeout: const Duration(seconds: 60),
      ),
    );
    try {
      await dio.put<void>(
        presignedUrl,
        data: bytes,
        options: Options(
          headers: {
            if (mimeType != null) 'Content-Type': mimeType,
            'Content-Length': bytes.length,
          },
        ),
      );
    } finally {
      dio.close(force: true);
    }
  }

  Future<FileUploadCompleteResult> completeUploadSession({
    required String uploadId,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/uploads/$uploadId/complete',
    );
    return FileUploadCompleteResult.fromJson(parseData(response.data));
  }
}
