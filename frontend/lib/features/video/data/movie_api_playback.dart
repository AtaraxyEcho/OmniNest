part of 'movie_api.dart';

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
