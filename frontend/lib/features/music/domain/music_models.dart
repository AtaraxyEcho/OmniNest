import 'dart:convert';

import 'package:omninest/features/music/domain/music_cover_paths.dart';

class MusicTrack {
  const MusicTrack({
    required this.id,
    required this.fileNodeId,
    required this.title,
    required this.artistName,
    required this.albumTitle,
    required this.format,
    required this.favorite,
    this.durationSeconds,
    this.bitrate,
    this.sampleRate,
    this.fileSize,
    this.lyricsRaw,
    this.lyricsTranslation,
    this.lyricsWords,
    this.genre,
    this.coverUrl,
    this.manualCoverUrl,
    this.hasManualOverride = false,
    this.coverThumbUrl,
    this.updatedAt,
    this.hue,
    this.releaseDate,
    this.trackNumber,
    this.discNumber,
  });

  factory MusicTrack.fromJson(Map<String, dynamic> json) {
    return MusicTrack(
      id: json['id']?.toString() ?? '',
      fileNodeId: json['fileNodeId']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Untitled Track',
      artistName: json['artistName']?.toString() ?? 'Unknown Artist',
      albumTitle: json['albumTitle']?.toString() ?? 'Unknown Album',
      durationSeconds: _nullableInt(json['durationSeconds']),
      format: json['format']?.toString() ?? 'AUDIO',
      bitrate: _nullableInt(json['bitrate']),
      sampleRate: _nullableInt(json['sampleRate']),
      fileSize: _nullableInt(json['fileSize']),
      lyricsRaw: json['lyricsRaw']?.toString(),
      lyricsTranslation: json['lyricsTranslation']?.toString(),
      lyricsWords: json['lyricsWords']?.toString(),
      genre: json['genre']?.toString(),
      coverUrl: json['coverUrl']?.toString(),
      manualCoverUrl: json['manualCoverUrl']?.toString(),
      hasManualOverride: _asBool(json['hasManualOverride']),
      favorite: _asBool(json['favorite']),
      updatedAt: _parseDateTime(json['updatedAt']),
      hue: _nullableInt(json['hue']),
      releaseDate: _parseDateTime(json['releaseDate']),
      trackNumber: _nullableInt(json['trackNumber']),
      discNumber: _nullableInt(json['discNumber']),
    );
  }

  final String id;
  final String fileNodeId;
  final String title;
  final String artistName;
  final String albumTitle;
  final int? durationSeconds;
  final String format;
  final int? bitrate;
  final int? sampleRate;
  final int? fileSize;
  final String? lyricsRaw;

  /// 歌词译文（独立于原文的 LRC 或纯文本），由在线平台提供。
  final String? lyricsTranslation;

  /// 逐字歌词载荷（网易云 `yrc`），由在线平台提供。
  ///
  /// 只在内存中随曲目对象流转：本地曲库与后端 DTO 都没有该字段，
  /// 换曲或重启后重新按需拉取。
  final String? lyricsWords;
  final String? genre;
  final String? coverUrl;

  /// 曲目人工设置的封面地址，与展示用的 [coverUrl] 分开以便编辑器回填。
  final String? manualCoverUrl;

  /// 服务端是否保留人工编辑前的快照，可用于跨端显示 Restore original。
  final bool hasManualOverride;

  /// 图片来源平台提供的缩略位地址；本地曲库走派生缩略图端点，见 [listCoverUrl]。
  final String? coverThumbUrl;
  final bool favorite;
  final DateTime? updatedAt;

  /// 曲目色相 0-359（样例 `--hue`），后端扫描/刮削回填；NULL 表示未提取，
  /// 展示层需回落到主题强调色，不能拿 id 哈希派生不可控色相。
  final int? hue;
  final DateTime? releaseDate;
  final int? trackNumber;
  final int? discNumber;

  String? get releaseDateText {
    final date = releaseDate;
    if (date == null) return null;
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  /// 列表与封面格子用的展示地址：优先平台缩放图，其次本地派生缩略图，缺省回退原图。
  String? get listCoverUrl {
    final thumb = coverThumbUrl?.trim() ?? '';
    if (thumb.isNotEmpty) {
      return thumb;
    }
    return musicCoverThumbnailPath(coverUrl);
  }

  String get durationText {
    final total = durationSeconds ?? 0;
    if (total <= 0) return '--:--';
    final minutes = total ~/ 60;
    final seconds = total % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  String get qualityText {
    final parts = <String>[];
    if (sampleRate != null && sampleRate! > 0) {
      final khz = sampleRate! / 1000;
      parts.add(
        '${khz.toStringAsFixed(khz.truncateToDouble() == khz ? 0 : 1)}kHz',
      );
    }
    if (bitrate != null && bitrate! > 0) parts.add('${bitrate}kbps');
    return parts.isEmpty ? format.toUpperCase() : parts.join(' / ');
  }

  static const int _lyricParseCacheLimit = 64;
  static final Map<(String?, String?, String?), List<MusicLyricLine>>
  _lyricParseCache = <(String?, String?, String?), List<MusicLyricLine>>{};

  List<MusicLyricLine> get lyricLines {
    final raw = lyricsRaw;
    final translation = lyricsTranslation;
    final words = lyricsWords;
    if ((raw == null || raw.isEmpty) && (words == null || words.isEmpty)) {
      return const <MusicLyricLine>[];
    }
    final key = (raw, translation, words);
    final cached = _lyricParseCache.remove(key);
    if (cached != null) {
      _lyricParseCache[key] = cached;
      return cached;
    }
    final parsed = List<MusicLyricLine>.unmodifiable(
      parseMusicLyrics(raw, translation: translation, wordLyrics: words),
    );
    _lyricParseCache[key] = parsed;
    if (_lyricParseCache.length > _lyricParseCacheLimit) {
      _lyricParseCache.remove(_lyricParseCache.keys.first);
    }
    return parsed;
  }

  MusicTrack copyWith({
    bool? favorite,
    String? lyricsRaw,
    String? lyricsTranslation,
    String? lyricsWords,
    String? genre,
  }) {
    return MusicTrack(
      id: id,
      fileNodeId: fileNodeId,
      title: title,
      artistName: artistName,
      albumTitle: albumTitle,
      durationSeconds: durationSeconds,
      format: format,
      bitrate: bitrate,
      sampleRate: sampleRate,
      fileSize: fileSize,
      lyricsRaw: lyricsRaw ?? this.lyricsRaw,
      lyricsTranslation: lyricsTranslation ?? this.lyricsTranslation,
      lyricsWords: lyricsWords ?? this.lyricsWords,
      genre: genre ?? this.genre,
      coverUrl: coverUrl,
      manualCoverUrl: manualCoverUrl,
      hasManualOverride: hasManualOverride,
      coverThumbUrl: coverThumbUrl,
      favorite: favorite ?? this.favorite,
      updatedAt: updatedAt,
      hue: hue,
      releaseDate: releaseDate,
      trackNumber: trackNumber,
      discNumber: discNumber,
    );
  }
}

/// 词级时间片：相对所在行起始位置的偏移与时长。
///
/// 网易云 `yrc` 的逐字数据用绝对毫秒表达行与词的时间，解析后统一换算成
/// "相对行首"，渲染层只关心行内进度。

class MusicAlbum {
  const MusicAlbum({
    required this.id,
    required this.title,
    required this.artistName,
    required this.trackCount,
    this.coverUrl,
    this.releaseDate,
    this.totalDuration,
    this.updatedAt,
  });

  factory MusicAlbum.fromJson(Map<String, dynamic> json) {
    return MusicAlbum(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Unknown Album',
      artistName: json['artistName']?.toString() ?? 'Unknown Artist',
      coverUrl: json['coverUrl']?.toString(),
      releaseDate: _parseDateTime(json['releaseDate']),
      totalDuration: _nullableInt(json['totalDuration']),
      trackCount: _asInt(json['trackCount']),
      updatedAt: _parseDateTime(json['updatedAt']),
    );
  }

  final String id;
  final String title;
  final String artistName;
  final String? coverUrl;
  final DateTime? releaseDate;
  final int? totalDuration;
  final int trackCount;
  final DateTime? updatedAt;

  /// 专辑格子用的展示地址：本地封面走派生缩略图，外部地址原样返回。
  String? get listCoverUrl => musicCoverThumbnailPath(coverUrl);
}

class MusicArtist {
  const MusicArtist({
    required this.id,
    required this.name,
    required this.trackCount,
    required this.albumCount,
    this.avatarUrl,
    this.updatedAt,
  });

  factory MusicArtist.fromJson(Map<String, dynamic> json) {
    return MusicArtist(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Unknown Artist',
      avatarUrl: json['avatarUrl']?.toString(),
      trackCount: _asInt(json['trackCount']),
      albumCount: _asInt(json['albumCount']),
      updatedAt: _parseDateTime(json['updatedAt']),
    );
  }

  final String id;
  final String name;
  final String? avatarUrl;
  final int trackCount;
  final int albumCount;
  final DateTime? updatedAt;

  /// 艺人格子用的展示地址：本地头像走派生缩略图，外部地址原样返回。
  String? get listCoverUrl => musicCoverThumbnailPath(avatarUrl);
}

class MusicPlaylist {
  const MusicPlaylist({
    required this.id,
    required this.name,
    required this.playlistType,
    required this.trackCount,
    this.description,
    this.coverFileId,
    this.coverUrl,
    this.updatedAt,
  });

  factory MusicPlaylist.fromJson(Map<String, dynamic> json) {
    return MusicPlaylist(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Untitled Playlist',
      description: json['description']?.toString(),
      playlistType: json['playlistType']?.toString() ?? 'CUSTOM',
      coverFileId: json['coverFileId']?.toString(),
      coverUrl: json['coverUrl']?.toString(),
      trackCount: _asInt(json['trackCount']),
      updatedAt: _parseDateTime(json['updatedAt']),
    );
  }

  final String id;
  final String name;
  final String? description;
  final String playlistType;
  final String? coverFileId;
  final String? coverUrl;
  final int trackCount;
  final DateTime? updatedAt;

  /// 歌单格子用的展示地址：本地封面走派生缩略图，外部地址原样返回。
  String? get listCoverUrl => musicCoverThumbnailPath(coverUrl);

  MusicPlaylist copyWith({int? trackCount}) {
    return MusicPlaylist(
      id: id,
      name: name,
      description: description,
      playlistType: playlistType,
      coverFileId: coverFileId,
      coverUrl: coverUrl,
      trackCount: trackCount ?? this.trackCount,
      updatedAt: updatedAt,
    );
  }
}

class MusicDashboard {
  const MusicDashboard({
    required this.trackCount,
    required this.albumCount,
    required this.artistCount,
    required this.playHistoryCount,
    required this.weekListeningSeconds,
    required this.itemsAddedToday,
    required this.recentTracks,
    required this.recentAlbums,
    required this.featuredArtists,
  });

  factory MusicDashboard.empty() {
    return const MusicDashboard(
      trackCount: 0,
      albumCount: 0,
      artistCount: 0,
      playHistoryCount: 0,
      weekListeningSeconds: 0,
      itemsAddedToday: 0,
      recentTracks: [],
      recentAlbums: [],
      featuredArtists: [],
    );
  }

  factory MusicDashboard.fromJson(Map<String, dynamic> json) {
    return MusicDashboard(
      trackCount: _asInt(json['trackCount']),
      albumCount: _asInt(json['albumCount']),
      artistCount: _asInt(json['artistCount']),
      playHistoryCount: _asInt(json['playHistoryCount']),
      weekListeningSeconds: _asInt(json['weekListeningSeconds']),
      itemsAddedToday: _asInt(json['itemsAddedToday']),
      recentTracks:
          _asMapList(json['recentTracks']).map(MusicTrack.fromJson).toList(),
      recentAlbums:
          _asMapList(json['recentAlbums']).map(MusicAlbum.fromJson).toList(),
      featuredArtists:
          _asMapList(
            json['featuredArtists'],
          ).map(MusicArtist.fromJson).toList(),
    );
  }

  final int trackCount;
  final int albumCount;
  final int artistCount;
  final int playHistoryCount;
  final int weekListeningSeconds;
  final int itemsAddedToday;
  final List<MusicTrack> recentTracks;
  final List<MusicAlbum> recentAlbums;
  final List<MusicArtist> featuredArtists;

  MusicDashboard copyWith({int? weekListeningSeconds}) {
    return MusicDashboard(
      trackCount: trackCount,
      albumCount: albumCount,
      artistCount: artistCount,
      playHistoryCount: playHistoryCount,
      weekListeningSeconds: weekListeningSeconds ?? this.weekListeningSeconds,
      itemsAddedToday: itemsAddedToday,
      recentTracks: recentTracks,
      recentAlbums: recentAlbums,
      featuredArtists: featuredArtists,
    );
  }
}

class MusicSearchResult {
  const MusicSearchResult({
    required this.tracks,
    required this.albums,
    required this.artists,
  });

  factory MusicSearchResult.fromJson(Map<String, dynamic> json) {
    return MusicSearchResult(
      tracks: _asMapList(json['tracks']).map(MusicTrack.fromJson).toList(),
      albums: _asMapList(json['albums']).map(MusicAlbum.fromJson).toList(),
      artists: _asMapList(json['artists']).map(MusicArtist.fromJson).toList(),
    );
  }

  final List<MusicTrack> tracks;
  final List<MusicAlbum> albums;
  final List<MusicArtist> artists;
}

class MusicScanJob {
  const MusicScanJob({
    required this.id,
    required this.status,
    required this.progress,
    required this.scannedFiles,
    this.message,
    this.details,
    this.createdAt,
  });

  factory MusicScanJob.fromJson(Map<String, dynamic> json) {
    return MusicScanJob(
      id: json['id']?.toString() ?? '',
      status: json['status']?.toString() ?? 'PENDING',
      progress: _asInt(json['progress']),
      scannedFiles: _asInt(json['scannedFiles']),
      message: json['message']?.toString(),
      details: json['details']?.toString(),
      createdAt: _parseDateTime(json['createdAt']),
    );
  }

  final String id;
  final String status;
  final int progress;
  final int scannedFiles;
  final String? message;
  final String? details;
  final DateTime? createdAt;
}

/// 外部数据源标识（MusicBrainz 等）。
class MusicExternalIds {
  const MusicExternalIds({
    this.musicbrainzRecordingId,
    this.musicbrainzArtistId,
    this.musicbrainzReleaseId,
    this.musicbrainzReleaseGroupId,
    this.additional = const {},
  });

  factory MusicExternalIds.fromJson(Map<String, dynamic> json) {
    return MusicExternalIds(
      musicbrainzRecordingId: json['musicbrainzRecordingId']?.toString(),
      musicbrainzArtistId: json['musicbrainzArtistId']?.toString(),
      musicbrainzReleaseId: json['musicbrainzReleaseId']?.toString(),
      musicbrainzReleaseGroupId: json['musicbrainzReleaseGroupId']?.toString(),
      additional: _stringMap(json)..removeWhere(
        (key, _) =>
            key == 'musicbrainzRecordingId' ||
            key == 'musicbrainzArtistId' ||
            key == 'musicbrainzReleaseId' ||
            key == 'musicbrainzReleaseGroupId',
      ),
    );
  }

  final String? musicbrainzRecordingId;
  final String? musicbrainzArtistId;
  final String? musicbrainzReleaseId;
  final String? musicbrainzReleaseGroupId;

  /// 其余未建模的外部标识键值。
  final Map<String, String> additional;

  Map<String, Object?> toJson() {
    return {
      if (musicbrainzRecordingId != null)
        'musicbrainzRecordingId': musicbrainzRecordingId,
      if (musicbrainzArtistId != null)
        'musicbrainzArtistId': musicbrainzArtistId,
      if (musicbrainzReleaseId != null)
        'musicbrainzReleaseId': musicbrainzReleaseId,
      if (musicbrainzReleaseGroupId != null)
        'musicbrainzReleaseGroupId': musicbrainzReleaseGroupId,
      ...additional,
    };
  }
}

/// 刮削来源附带的提供方元数据。
class MusicProviderMetadata {
  const MusicProviderMetadata({
    this.provider,
    this.coverUrl,
    this.score,
    this.additional = const {},
  });

  factory MusicProviderMetadata.fromJson(Map<String, dynamic> json) {
    return MusicProviderMetadata(
      provider: json['provider']?.toString(),
      coverUrl: json['coverUrl']?.toString(),
      score: _nullableInt(json['score']),
      additional: _stringMap(json)..removeWhere(
        (key, _) => key == 'provider' || key == 'coverUrl' || key == 'score',
      ),
    );
  }

  final String? provider;
  final String? coverUrl;
  final int? score;

  /// 其余未建模的提供方元数据键值。
  final Map<String, String> additional;

  Map<String, Object?> toJson() {
    return {
      if (provider != null) 'provider': provider,
      if (coverUrl != null) 'coverUrl': coverUrl,
      if (score != null) 'score': score,
      ...additional,
    };
  }
}

class MusicScrapeCandidate {
  const MusicScrapeCandidate({
    required this.provider,
    required this.externalId,
    required this.title,
    required this.artistName,
    required this.albumTitle,
    this.releaseDate,
    this.durationSeconds,
    this.trackNumber,
    this.discNumber,
    this.coverUrl,
    this.score,
    this.genre,
    this.externalIds = const MusicExternalIds(),
    this.providerMetadata = const MusicProviderMetadata(),
  });

  factory MusicScrapeCandidate.fromJson(Map<String, dynamic> json) {
    return MusicScrapeCandidate(
      provider: json['provider']?.toString() ?? '',
      externalId: json['externalId']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Untitled Track',
      artistName: json['artistName']?.toString() ?? 'Unknown Artist',
      albumTitle: json['albumTitle']?.toString() ?? 'Unknown Album',
      releaseDate: _parseDateTime(json['releaseDate']),
      durationSeconds: _nullableInt(json['durationSeconds']),
      trackNumber: _nullableInt(json['trackNumber']),
      discNumber: _nullableInt(json['discNumber']),
      coverUrl: json['coverUrl']?.toString(),
      score: _nullableInt(json['score']),
      genre: json['genre']?.toString(),
      externalIds: MusicExternalIds.fromJson(_asMap(json['externalIds'])),
      providerMetadata: MusicProviderMetadata.fromJson(
        _asMap(json['providerMetadata']),
      ),
    );
  }

  final String provider;
  final String externalId;
  final String title;
  final String artistName;
  final String albumTitle;
  final DateTime? releaseDate;
  final int? durationSeconds;
  final int? trackNumber;
  final int? discNumber;
  final String? coverUrl;
  final int? score;
  final String? genre;
  final MusicExternalIds externalIds;
  final MusicProviderMetadata providerMetadata;

  /// 发行日期可读格式；无日期时返回 null，由展示层用 ARB 填充。
  String? get releaseText {
    final date = releaseDate;
    if (date == null) return null;
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  String get durationText {
    final total = durationSeconds ?? 0;
    if (total <= 0) return '--:--';
    final minutes = total ~/ 60;
    final seconds = total % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  String get scoreText => score == null ? '--' : '$score';

  Map<String, dynamic> toApplyJson({Set<String>? fields, String? lyricsRaw}) {
    return {
      'provider': provider,
      'externalId': externalId,
      'title': title,
      'artistName': artistName,
      'albumTitle': albumTitle,
      'releaseDate': releaseDate?.toIso8601String().split('T').first,
      'durationSeconds': durationSeconds,
      'trackNumber': trackNumber,
      'discNumber': discNumber,
      'coverUrl': coverUrl,
      'score': score,
      'genre': genre,
      'externalIds': externalIds.toJson(),
      'providerMetadata': providerMetadata.toJson(),
      if (fields != null && fields.isNotEmpty) 'fields': fields.toList(),
      if (lyricsRaw != null && lyricsRaw.trim().isNotEmpty)
        'lyricsRaw': lyricsRaw,
    };
  }
}

int _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

int? _nullableInt(dynamic value) {
  if (value == null || value.toString().isEmpty) return null;
  return _asInt(value);
}

bool _asBool(dynamic value) {
  if (value is bool) return value;
  return value?.toString().toLowerCase() == 'true';
}

DateTime? _parseDateTime(dynamic value) {
  if (value == null || value.toString().isEmpty) return null;
  return DateTime.tryParse(value.toString().replaceFirst(' ', 'T'))?.toLocal();
}

List<Map<String, dynamic>> _asMapList(dynamic value) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((item) => Map<String, dynamic>.from(item))
      .toList();
}

Map<String, dynamic> _asMap(dynamic value) {
  if (value is! Map) return const {};
  return Map<String, dynamic>.from(value);
}

Map<String, String> _stringMap(Map<String, dynamic> json) {
  return json.map((key, value) => MapEntry(key, value?.toString() ?? ''));
}

class MusicPagedResult<T> {
  const MusicPagedResult({
    required this.items,
    this.page = 0,
    this.size = 0,
    this.totalElements = 0,
  });

  final List<T> items;
  final int page;
  final int size;
  final int totalElements;

  bool get hasMore => (page + 1) * size < totalElements;
}

/// 在线平台歌词：原文、独立译文与逐字载荷。

/// 解析歌词原文。
///
/// 支持：
/// - 标准 LRC（含同时间戳 `<=20ms` 双行 LRC 自动合并为原文+译文）
/// - 增强 LRC（`ELRC` 行内 `<mm:ss.xx>word` 逐字时间戳）
/// - 网易云 `yrc`（`[startMs,durMs](wordStartMs,wordDurMs,0)text`）与行级 JSON
/// - 酷狗 `krc`（`[startMs,durMs]<offsetMs,durMs,0>word`）
///
/// [translation] 为独立译文（LRC 或纯文本），按时间戳就近对齐；[wordLyrics]
/// 为逐字载荷（`yrc` / `elrc` / `krc`），逐行匹配后挂到对应行的 [MusicLyricLine.words] 上。
List<MusicLyricLine> parseMusicLyrics(
  String? raw, {
  String? translation,
  String? wordLyrics,
}) {
  final normalizedRaw = _normalizeMusicLyricText(raw);
  if (normalizedRaw == null || normalizedRaw.trim().isEmpty) {
    return const [];
  }
  final lines = <MusicLyricLine>[];
  final timestampPattern = RegExp(r'\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]');
  final elrcWordPattern = RegExp(r'<(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?>');
  final yrcOrKrcHeaderPattern = RegExp(r'^\[(\d+),(\d+)\]');

  final translationByPosition = _parseTranslationTimestamps(
    _normalizeMusicLyricText(translation),
  );
  final wordsByPosition = parseMusicLyricWords(
    _normalizeMusicLyricText(wordLyrics),
  );

  String? nearestText(Map<Duration, String> table, Duration position) {
    if (table.isEmpty) {
      return null;
    }
    final exact = table[position];
    if (exact != null) {
      return exact;
    }
    const tolerance = Duration(milliseconds: 500);
    String? best;
    Duration? bestDistance;
    for (final entry in table.entries) {
      final distance = (entry.key - position).abs();
      if (distance <= tolerance &&
          (bestDistance == null || distance < bestDistance)) {
        bestDistance = distance;
        best = entry.value;
      }
    }
    return best;
  }

  for (final rawLine in normalizedRaw.split(RegExp(r'\r?\n'))) {
    final trimmed = rawLine.trim();
    if (trimmed.isEmpty) continue;

    final structured = _parseNeteaseLyricJsonLine(trimmed);
    if (structured != null) {
      lines.add(
        MusicLyricLine(
          position: structured.position,
          text: structured.text,
          translation: nearestText(translationByPosition, structured.position),
          words: _nearestWords(wordsByPosition, structured.position),
        ),
      );
      continue;
    }

    final matches = timestampPattern.allMatches(rawLine).toList();
    if (matches.isEmpty) {
      final header = yrcOrKrcHeaderPattern.firstMatch(trimmed);
      if (header != null) {
        final startMs = int.tryParse(header.group(1) ?? '');
        if (startMs != null) {
          final body = trimmed.substring(header.end);
          final parsedWords = _parseYrcOrKrcBodyWords(body, startMs);
          final text =
              parsedWords.isNotEmpty
                  ? parsedWords.map((w) => w.text).join().trim()
                  : _yrcLineText(body);
          if (text.isNotEmpty) {
            final position = Duration(milliseconds: startMs);
            final matchedWords = _nearestWords(wordsByPosition, position);
            lines.add(
              MusicLyricLine(
                position: position,
                text: text,
                translation: nearestText(translationByPosition, position),
                words:
                    matchedWords.isNotEmpty
                        ? matchedWords
                        : List<MusicLyricWord>.unmodifiable(parsedWords),
              ),
            );
          }
        }
      }
      continue;
    }

    final bodyAfterTimestamps = rawLine.replaceAll(timestampPattern, '');
    final hasInlineElrc = elrcWordPattern.hasMatch(bodyAfterTimestamps);
    final cleanText =
        hasInlineElrc
            ? bodyAfterTimestamps.replaceAll(elrcWordPattern, '').trim()
            : bodyAfterTimestamps.trim();
    if (cleanText.isEmpty) {
      continue;
    }

    for (final match in matches) {
      final position = _durationFromLrcMatch(match);
      final externalWords = _nearestWords(wordsByPosition, position);
      final inlineWords =
          externalWords.isEmpty && hasInlineElrc
              ? _parseElrcInlineWords(bodyAfterTimestamps, position)
              : const <MusicLyricWord>[];
      lines.add(
        MusicLyricLine(
          position: position,
          text: cleanText,
          translation: nearestText(translationByPosition, position),
          words: externalWords.isNotEmpty ? externalWords : inlineWords,
        ),
      );
    }
  }

  lines.sort((left, right) => left.position.compareTo(right.position));

  // 同时间戳（<=20ms）双行 LRC 自动合并为双语对照（原文在上、译文在下）。
  if (lines.length < 2) {
    return lines;
  }
  const mergeThreshold = Duration(milliseconds: 20);
  final merged = <MusicLyricLine>[];
  var index = 0;
  while (index < lines.length) {
    final current = lines[index];
    if (index + 1 < lines.length) {
      final next = lines[index + 1];
      final diff = (next.position - current.position).abs();
      if (diff <= mergeThreshold &&
          !current.hasTranslation &&
          next.text.trim().isNotEmpty &&
          next.text.trim() != current.text.trim()) {
        merged.add(
          current.copyWith(
            translation: next.text.trim(),
            words: current.words.isNotEmpty ? current.words : next.words,
          ),
        );
        index += 2;
        continue;
      }
    }
    merged.add(current);
    index += 1;
  }
  return merged;
}

Duration _durationFromLrcMatch(RegExpMatch match) {
  final minutes = int.tryParse(match.group(1) ?? '') ?? 0;
  final seconds = int.tryParse(match.group(2) ?? '') ?? 0;
  final fraction = match.group(3) ?? '0';
  final millis = _lyricFractionToMilliseconds(fraction);
  return Duration(minutes: minutes, seconds: seconds, milliseconds: millis);
}

/// 解析增强 LRC 行内 `<mm:ss.xx>word` 逐字时间戳。
List<MusicLyricWord> _parseElrcInlineWords(String body, Duration linePosition) {
  final elrcTag = RegExp(r'<(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?>');
  final matches = elrcTag.allMatches(body).toList(growable: false);
  if (matches.isEmpty) return const <MusicLyricWord>[];

  final words = <MusicLyricWord>[];
  final lineStartMs = linePosition.inMilliseconds;

  // 若首个 `<mm:ss.xx>` 前有文本，视作从行首到首个标签的词元。
  final leading = body.substring(0, matches.first.start);
  if (leading.isNotEmpty) {
    final firstStartMs = _durationFromLrcMatch(matches.first).inMilliseconds;
    final durMs = (firstStartMs - lineStartMs).clamp(0, 60000);
    final leadingSpan = Duration(milliseconds: durMs > 0 ? durMs : 300);
    words.add(
      MusicLyricWord(
        offset: Duration.zero,
        duration: leadingSpan,
        text: leading,
      ),
    );
  }

  for (var i = 0; i < matches.length; i++) {
    final currentMatch = matches[i];
    final wordStartMs = _durationFromLrcMatch(currentMatch).inMilliseconds;
    final textEnd = i + 1 < matches.length ? matches[i + 1].start : body.length;
    final wordText = body.substring(currentMatch.end, textEnd);
    if (wordText.isEmpty) continue;
    final nextStartMs =
        i + 1 < matches.length
            ? _durationFromLrcMatch(matches[i + 1]).inMilliseconds
            : wordStartMs + 600;
    final offsetMs = wordStartMs - lineStartMs;
    final durMs = nextStartMs - wordStartMs;
    final wordSpan = Duration(milliseconds: durMs > 0 ? durMs : 300);
    words.add(
      MusicLyricWord(
        offset: Duration(milliseconds: offsetMs < 0 ? 0 : offsetMs),
        duration: wordSpan,
        text: wordText,
      ),
    );
  }
  return List<MusicLyricWord>.unmodifiable(words);
}

/// 解析单行 YRC `(absStartMs,durMs,0)text` 或 KRC `<offsetMs,durMs,0>text` 词元列表。
List<MusicLyricWord> _parseYrcOrKrcBodyWords(String body, int lineStartMs) {
  final yrcWord = RegExp(r'\((\d+),(\d+),\d+\)([^()]*)');
  final krcWord = RegExp(r'<(\d+),(\d+),\d+>([^<>]*)');

  final words = <MusicLyricWord>[];
  final yrcMatches = yrcWord.allMatches(body).toList(growable: false);
  if (yrcMatches.isNotEmpty) {
    for (final match in yrcMatches) {
      _addWord(
        words,
        match.group(3),
        match.group(1),
        match.group(2),
        lineStartMs,
      );
    }
    return words;
  }

  final krcMatches = krcWord.allMatches(body).toList(growable: false);
  if (krcMatches.isNotEmpty) {
    for (final match in krcMatches) {
      final offset = int.tryParse(match.group(1) ?? '');
      final duration = int.tryParse(match.group(2) ?? '') ?? 0;
      final text = match.group(3);
      if (offset == null || text == null) continue;
      final span = Duration(milliseconds: duration < 0 ? 0 : duration);
      words.add(
        MusicLyricWord(
          offset: Duration(milliseconds: offset < 0 ? 0 : offset),
          duration: span,
          text: text,
        ),
      );
    }
  }
  return words;
}

/// 网易云逐字歌词的行级 JSON 载荷。
_StructuredMusicLyricLine? _parseNeteaseLyricJsonLine(String line) {
  if (!line.startsWith('{') && !line.startsWith('[')) {
    return null;
  }
  try {
    final decoded = jsonDecode(line);
    if (decoded is Map) {
      return _structuredLineFromJson(decoded);
    }
    if (decoded is List && decoded.length == 1 && decoded.first is Map) {
      return _structuredLineFromJson(decoded.first as Map);
    }
  } on FormatException {
    // 不是 JSON 的歌词行继续按 LRC/YRC/KRC 解析。
  }
  return null;
}

_StructuredMusicLyricLine? _structuredLineFromJson(Map value) {
  final startMs = _lyricMilliseconds(value['t']);
  final content = value['c'];
  if (startMs == null || content is! List) {
    return null;
  }
  final text =
      content
          .map((part) => part is Map ? part['tx']?.toString() ?? '' : '')
          .join();
  if (text.trim().isEmpty) {
    return null;
  }
  return _StructuredMusicLyricLine(
    position: Duration(milliseconds: startMs),
    text: text.trim(),
  );
}

int? _lyricMilliseconds(Object? value) {
  if (value is num) {
    return value.round();
  }
  return int.tryParse(value?.toString() ?? '');
}

String _yrcLineText(String body) {
  final wordPattern = RegExp(r'\((\d+),(\d+),\d+\)([^()]*)');
  final yrc =
      wordPattern
          .allMatches(body)
          .map((match) => match.group(3) ?? '')
          .join()
          .trim();
  if (yrc.isNotEmpty) return yrc;
  final krcPattern = RegExp(r'<(\d+),(\d+),\d+>([^<>]*)');
  return krcPattern
      .allMatches(body)
      .map((match) => match.group(3) ?? '')
      .join()
      .trim();
}

class _StructuredMusicLyricLine {
  const _StructuredMusicLyricLine({required this.position, required this.text});

  final Duration position;
  final String text;
}

/// 解析逐字歌词载荷（支持网易云 `yrc`、酷狗 `krc` 与增强 LRC `elrc`），
/// 返回「行起始时间 → 词列表」。
Map<Duration, List<MusicLyricWord>> parseMusicLyricWords(String? raw) {
  final result = <Duration, List<MusicLyricWord>>{};
  final normalizedRaw = _normalizeMusicLyricText(raw);
  if (normalizedRaw == null || normalizedRaw.trim().isEmpty) {
    return result;
  }
  final yrcOrKrcHeader = RegExp(r'^\[(\d+),(\d+)\]');
  final lrcTimestamp = RegExp(r'\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]');
  final elrcTag = RegExp(r'<(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?>');

  for (final rawLine in normalizedRaw.split(RegExp(r'\r?\n'))) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;

    final header = yrcOrKrcHeader.firstMatch(line);
    if (header != null) {
      final startMs = int.tryParse(header.group(1) ?? '');
      if (startMs == null) continue;
      final body = line.substring(header.end);
      final words = _parseYrcOrKrcBodyWords(body, startMs);
      if (words.isEmpty) continue;
      final position = Duration(milliseconds: startMs);
      result.putIfAbsent(
        position,
        () => List<MusicLyricWord>.unmodifiable(words),
      );
      continue;
    }

    // 增强 LRC（ELRC）：`[mm:ss.xx]<mm:ss.xx>word...`
    final lrcMatches = lrcTimestamp.allMatches(line).toList(growable: false);
    if (lrcMatches.isNotEmpty) {
      final body = line.replaceAll(lrcTimestamp, '');
      if (!elrcTag.hasMatch(body)) continue;
      for (final match in lrcMatches) {
        final position = _durationFromLrcMatch(match);
        final words = _parseElrcInlineWords(body, position);
        if (words.isNotEmpty) {
          result.putIfAbsent(position, () => words);
        }
      }
    }
  }
  return result;
}

/// 兼容部分第三方代理把歌词先按 Latin-1 转了一次或把 Unicode 转义保留为文本。
String? _normalizeMusicLyricText(String? value) {
  if (value == null || value.isEmpty) {
    return value;
  }
  var text = value.replaceAllMapped(
    RegExp(r'\\u([0-9a-fA-F]{4})'),
    (match) => String.fromCharCode(int.parse(match.group(1)!, radix: 16)),
  );
  text = text
      .replaceAll(r'\r\n', '\n')
      .replaceAll(r'\n', '\n')
      .replaceAll(r'\r', '\r');
  if (!_looksLikeMojibake(text)) {
    return text;
  }
  try {
    final bytes = _mojibakeBytes(text);
    if (bytes == null) {
      return text;
    }
    final repaired = utf8.decode(bytes, allowMalformed: false);
    if (_mojibakeMarkerCount(repaired) < _mojibakeMarkerCount(text)) {
      text = repaired;
    }
  } on FormatException {
    // 非 UTF-8 的合法拉丁歌词保持原文。
  }
  return text;
}

bool _looksLikeMojibake(String value) => _mojibakeMarkerCount(value) >= 2;

int _mojibakeMarkerCount(String value) {
  const markers = <String>{
    'Ã',
    'Â',
    'â',
    'ä',
    'æ',
    'ç',
    'å',
    'è',
    'é',
    'ï',
    '',
  };
  var count = 0;
  for (final rune in value.runes) {
    if (markers.contains(String.fromCharCode(rune))) {
      count++;
    }
  }
  return count;
}

List<int>? _mojibakeBytes(String value) {
  const cp1252 = <int, int>{
    0x20ac: 0x80,
    0x201a: 0x82,
    0x192: 0x83,
    0x201e: 0x84,
    0x2026: 0x85,
    0x2020: 0x86,
    0x2021: 0x87,
    0x2c6: 0x88,
    0x2030: 0x89,
    0x160: 0x8a,
    0x2039: 0x8b,
    0x152: 0x8c,
    0x17d: 0x8e,
    0x2018: 0x91,
    0x2019: 0x92,
    0x201c: 0x93,
    0x201d: 0x94,
    0x2022: 0x95,
    0x2013: 0x96,
    0x2014: 0x97,
    0x2dc: 0x98,
    0x2122: 0x99,
    0x161: 0x9a,
    0x203a: 0x9b,
    0x153: 0x9c,
    0x17e: 0x9e,
    0x178: 0x9f,
  };
  final bytes = <int>[];
  for (final rune in value.runes) {
    if (rune <= 0xff) {
      bytes.add(rune);
    } else {
      final mapped = cp1252[rune];
      if (mapped == null) {
        return null;
      }
      bytes.add(mapped);
    }
  }
  return bytes;
}

void _addWord(
  List<MusicLyricWord> words,
  String? text,
  String? startMs,
  String? durationMs,
  int lineStartMs,
) {
  final start = int.tryParse(startMs ?? '');
  if (start == null || text == null) {
    return;
  }
  final duration = int.tryParse(durationMs ?? '') ?? 0;
  final offset = start - lineStartMs;
  final span = Duration(milliseconds: duration < 0 ? 0 : duration);
  words.add(
    MusicLyricWord(
      offset: Duration(milliseconds: offset < 0 ? 0 : offset),
      duration: span,
      text: text,
    ),
  );
}

List<MusicLyricWord> _nearestWords(
  Map<Duration, List<MusicLyricWord>> table,
  Duration position,
) {
  if (table.isEmpty) {
    return const <MusicLyricWord>[];
  }
  final exact = table[position];
  if (exact != null) {
    return exact;
  }
  const tolerance = Duration(milliseconds: 500);
  List<MusicLyricWord>? best;
  Duration? bestStart;
  Duration? bestDistance;
  for (final entry in table.entries) {
    final distance = (entry.key - position).abs();
    if (distance <= tolerance &&
        (bestDistance == null || distance < bestDistance)) {
      bestDistance = distance;
      bestStart = entry.key;
      best = entry.value;
    }
  }
  if (best == null || bestStart == null) {
    return const <MusicLyricWord>[];
  }
  final shift = bestStart - position;
  if (shift == Duration.zero) {
    return best;
  }
  return List<MusicLyricWord>.unmodifiable([
    for (final word in best)
      MusicLyricWord(
        offset: word.offset + shift,
        duration: word.duration,
        text: word.text,
      ),
  ]);
}

Map<Duration, String> _parseTranslationTimestamps(String? translation) {
  final result = <Duration, String>{};
  if (translation == null || translation.trim().isEmpty) {
    return result;
  }
  final timestampPattern = RegExp(r'\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]');
  for (final rawLine in translation.split(RegExp(r'\r?\n'))) {
    final matches = timestampPattern.allMatches(rawLine).toList();
    if (matches.isEmpty) {
      continue;
    }
    final text = rawLine.replaceAll(timestampPattern, '').trim();
    if (text.isEmpty) {
      continue;
    }
    final position = _durationFromLrcMatch(matches.first);
    result.putIfAbsent(position, () => text);
  }
  return result;
}

int _lyricFractionToMilliseconds(String fraction) {
  if (fraction.isEmpty) {
    return 0;
  }
  final digits = fraction.length >= 3 ? fraction.substring(0, 3) : fraction;
  final value = int.tryParse(digits) ?? 0;
  if (digits.length == 1) {
    return value * 100;
  }
  if (digits.length == 2) {
    return value * 10;
  }
  return value;
}

class MusicLyricWord {
  const MusicLyricWord({
    required this.offset,
    required this.duration,
    required this.text,
  });

  /// 相对所在行起始位置的偏移；行首早于锚点时可为负值（见 `_nearestWords`）。
  final Duration offset;
  final Duration duration;
  final String text;

  Duration get end => offset + duration;

  /// 是否为空白词元：`yrc` 常用一个长时长的空白词元承载句后的静默与间奏，
  /// 它不是演唱时长。
  bool get isBlank => text.trim().isEmpty;
}

class MusicLyricLine {
  const MusicLyricLine({
    required this.position,
    required this.text,
    this.translation,
    this.words = const <MusicLyricWord>[],
  });

  final Duration position;
  final String text;

  /// 译文行（按时间戳就近对齐或同时间戳双行 LRC 自动合并）。
  final String? translation;

  /// 词级时间轴：为空表示只有行级时间戳（本地 LRC 或平台未返回逐字数据）。
  ///
  /// 词级数据缺失时渲染层按 [estimatedVocalSpan] 平滑降级填充，唱完即停满格。
  final List<MusicLyricWord> words;

  bool get hasTranslation =>
      translation != null && translation!.trim().isNotEmpty;

  bool get hasWords => words.isNotEmpty;

  /// 词级数据的结束时间（相对行首）；无词级数据时为 null。
  Duration? get wordsEnd => words.isEmpty ? null : words.last.end;

  /// 最后一个非空白词元的结束时间（相对行首）：歌手唱完本句的时刻。
  /// 全是空白词元（句后静默）时为 null。
  Duration? get vocalEnd {
    Duration? end;
    for (final word in words) {
      if (word.isBlank) {
        continue;
      }
      final wordEnd = word.end;
      if (end == null || wordEnd > end) {
        end = wordEnd;
      }
    }
    return end;
  }

  /// 行内时间 [withinLine] 对应的逐字填充比例（0..1）＝已完成词时长 / 总演唱时长。
  ///
  /// 无词级数据或总演唱时长为 0 时返回 null；渲染层在 null 时按 [span] 封顶的
  /// 估算演唱时长填充（见 [estimatedVocalSpan]），唱完即停在满格。
  double? fillProgressAt(Duration withinLine) =>
      fillStateAt(withinLine)?.fraction;

  /// 统一进度计算：有逐字数据时按词元真实 `offset/duration` 精确推进，
  /// 无逐字数据时自动复用 [estimatedVocalSpan] 平滑降级。
  double progressAt(Duration withinLine, {required Duration lineSpan}) {
    if (withinLine <= Duration.zero) {
      return 0.0;
    }
    final wordProgress = fillProgressAt(withinLine);
    if (wordProgress != null) {
      return wordProgress;
    }
    final vocalSpan = estimatedVocalSpan(lineSpan);
    if (vocalSpan <= Duration.zero) {
      return 1.0;
    }
    return (withinLine.inMilliseconds / vocalSpan.inMilliseconds)
        .clamp(0.0, 1.0)
        .toDouble();
  }

  /// 行内时间 [withinLine] 处的填充进度，以及补间可以安全推进到的下一个目标。
  ({double fraction, double nextFraction, Duration toNextFraction})?
  fillStateAt(Duration withinLine) {
    if (words.isEmpty) {
      return null;
    }
    var totalMs = 0;
    for (final word in words) {
      if (word.isBlank) {
        continue;
      }
      totalMs += word.duration.inMilliseconds;
    }
    if (totalMs <= 0) {
      return null;
    }
    double ratio(int completedMs) =>
        (completedMs / totalMs).clamp(0.0, 1.0).toDouble();
    var completedMs = 0;
    for (final word in words) {
      if (word.isBlank) {
        continue;
      }
      final end = word.offset + word.duration;
      if (withinLine < word.offset) {
        final current = ratio(completedMs);
        return (
          fraction: current,
          nextFraction: current,
          toNextFraction: word.offset - withinLine,
        );
      }
      final beforeMs = completedMs;
      if (withinLine < end) {
        completedMs += (withinLine - word.offset).inMilliseconds;
        return (
          fraction: ratio(completedMs),
          nextFraction: ratio(beforeMs + word.duration.inMilliseconds),
          toNextFraction: end - withinLine,
        );
      }
      completedMs = beforeMs + word.duration.inMilliseconds;
    }
    return (fraction: 1.0, nextFraction: 1.0, toNextFraction: Duration.zero);
  }

  /// 无词级时间轴时的演唱时长估算：字符数 × 平均语速（300ms），最低 1200ms，
  /// 并以 [span]（本行与下一行的间隙）封顶。唱完即停在满格，不拖慢间奏。
  Duration estimatedVocalSpan(Duration span) {
    const msPerCharacter = 300;
    const minMs = 1200;
    final spanMs = span.inMilliseconds;
    if (spanMs <= 0) {
      return Duration.zero;
    }
    var ms = text.runes.length * msPerCharacter;
    if (ms < minMs) {
      ms = minMs;
    }
    if (ms > spanMs) {
      ms = spanMs;
    }
    return Duration(milliseconds: ms);
  }

  MusicLyricLine copyWith({
    Duration? position,
    String? text,
    String? translation,
    List<MusicLyricWord>? words,
  }) {
    return MusicLyricLine(
      position: position ?? this.position,
      text: text ?? this.text,
      translation: translation ?? this.translation,
      words: words ?? this.words,
    );
  }
}

class MusicPlatformLyrics {
  const MusicPlatformLyrics({
    required this.lyrics,
    this.translation,
    this.words,
  });

  final String lyrics;
  final String? translation;

  /// 逐字歌词原始载荷（网易云 `yrc` / `elrc` / `krc`），平台不提供时为 null。
  final String? words;
}

/// Lrclib 歌词搜索候选结果。
class MusicLyricsResult {
  const MusicLyricsResult({
    this.plainLyrics,
    this.syncedLyrics,
    this.trackName,
    this.artistName,
    this.albumName,
  });

  final String? plainLyrics;
  final String? syncedLyrics;
  final String? trackName;
  final String? artistName;
  final String? albumName;

  factory MusicLyricsResult.fromJson(Map<String, dynamic> json) {
    return MusicLyricsResult(
      plainLyrics: json['plainLyrics']?.toString(),
      syncedLyrics: json['syncedLyrics']?.toString(),
      trackName: json['trackName']?.toString(),
      artistName: json['artistName']?.toString(),
      albumName: json['albumName']?.toString(),
    );
  }

  /// 优先返回带时间轴的歌词，其次纯文本。
  String? get bestLyrics {
    final synced = syncedLyrics?.trim();
    if (synced != null && synced.isNotEmpty) {
      return synced;
    }
    final plain = plainLyrics?.trim();
    if (plain != null && plain.isNotEmpty) {
      return plain;
    }
    return null;
  }

  bool get isSynced => (syncedLyrics?.trim().isNotEmpty ?? false);

  int get lineCount {
    final raw = bestLyrics;
    if (raw == null || raw.isEmpty) return 0;
    return raw
        .split(RegExp(r'\r?\n'))
        .where((line) => line.trim().isNotEmpty)
        .length;
  }
}

class MusicPlaybackPlan {
  const MusicPlaybackPlan({
    required this.trackId,
    required this.url,
    this.expiresAt,
    this.durationSeconds,
    this.format,
    this.quality,
  });

  factory MusicPlaybackPlan.fromJson(Map<String, dynamic> json) {
    return MusicPlaybackPlan(
      trackId: json['trackId']?.toString() ?? '',
      url: json['url']?.toString() ?? '',
      expiresAt: _parseDateTime(json['expiresAt']),
      durationSeconds: _nullableInt(json['durationSeconds']),
      format: json['format']?.toString(),
      quality: json['quality']?.toString(),
    );
  }

  final String trackId;
  final String url;
  final DateTime? expiresAt;
  final int? durationSeconds;
  final String? format;

  /// 在线曲目由平台实际签发的音质档位（如 lossless / exhigh）；
  /// 本地曲目为 null（真实采样率/码率在曲目元数据上）。
  final String? quality;

  MusicPlaybackPlan copyWith({
    String? trackId,
    String? url,
    DateTime? expiresAt,
    int? durationSeconds,
    String? format,
    String? quality,
  }) {
    return MusicPlaybackPlan(
      trackId: trackId ?? this.trackId,
      url: url ?? this.url,
      expiresAt: expiresAt ?? this.expiresAt,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      format: format ?? this.format,
      quality: quality ?? this.quality,
    );
  }
}

class MusicPlaybackPosition {
  const MusicPlaybackPosition({
    required this.trackId,
    required this.positionSeconds,
  });

  factory MusicPlaybackPosition.fromJson(Map<String, dynamic> json) {
    return MusicPlaybackPosition(
      trackId: json['trackId']?.toString() ?? '',
      positionSeconds: _asInt(json['positionSeconds']),
    );
  }

  final String trackId;
  final int positionSeconds;
}

/// 本地与服务端共享的音乐播放进度快照。
class MusicPlaybackProgress {
  const MusicPlaybackProgress({
    required this.playableKey,
    required this.positionSeconds,
    required this.durationSeconds,
    required this.completed,
    required this.updatedAt,
    this.version = 0,
  });

  factory MusicPlaybackProgress.fromJson(Map<String, dynamic> json) {
    return MusicPlaybackProgress(
      playableKey: json['playableKey']?.toString() ?? '',
      positionSeconds: _asInt(json['positionSeconds']),
      durationSeconds: _asInt(json['durationSeconds']),
      completed: _asBool(json['completed']),
      updatedAt:
          _parseDateTime(json['updatedAt'] ?? json['clientUpdatedAt']) ??
          DateTime.now(),
      version: _asInt(json['version']),
    );
  }

  final String playableKey;
  final int positionSeconds;
  final int durationSeconds;
  final bool completed;
  final DateTime updatedAt;
  final int version;

  double get progressPercent {
    if (durationSeconds <= 0) {
      return 0;
    }
    return (positionSeconds * 100 / durationSeconds)
        .clamp(0.0, 100.0)
        .toDouble();
  }

  Map<String, dynamic> toSaveJson() {
    return {
      'playableKey': playableKey,
      'positionSeconds': positionSeconds,
      'durationSeconds': durationSeconds,
      'completed': completed,
      'clientUpdatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }
}

class MusicRecentEntry {
  const MusicRecentEntry({
    required this.playableKey,
    required this.playedAt,
    this.localTrack,
    this.onlineTrack,
  });

  final String playableKey;
  final MusicTrack? localTrack;
  final OnlineTrack? onlineTrack;
  final DateTime playedAt;

  factory MusicRecentEntry.fromJson(Map<String, dynamic> json) {
    final localTrack = json['localTrack'];
    final onlineTrack = json['onlineTrack'];
    return MusicRecentEntry(
      playableKey: json['playableKey']?.toString() ?? '',
      localTrack:
          localTrack is Map
              ? MusicTrack.fromJson(Map<String, dynamic>.from(localTrack))
              : null,
      onlineTrack:
          onlineTrack is Map
              ? OnlineTrack.fromJson(Map<String, dynamic>.from(onlineTrack))
              : null,
      playedAt: _parseDateTime(json['playedAt']) ?? DateTime.now(),
    );
  }
}

/// 播放历史条目，覆盖本地与在线播放来源。
class MusicPlayHistoryEntry {
  const MusicPlayHistoryEntry({
    required this.playableKey,
    required this.title,
    required this.artistName,
    required this.playedAt,
    this.albumTitle,
    this.coverUrl,
    this.durationSeconds,
    this.platform,
  });

  final String playableKey;
  final String title;
  final String artistName;
  final String? albumTitle;
  final String? coverUrl;

  /// 历史列表行用的展示地址：本地封面走派生缩略图，外部地址原样返回。
  String? get listCoverUrl => musicCoverThumbnailPath(coverUrl);
  final int? durationSeconds;
  final String? platform;
  final DateTime playedAt;

  factory MusicPlayHistoryEntry.fromJson(Map<String, dynamic> json) {
    return MusicPlayHistoryEntry(
      playableKey: json['playableKey']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      artistName: json['artistName']?.toString() ?? '',
      albumTitle: json['albumTitle']?.toString(),
      coverUrl: json['coverUrl']?.toString(),
      durationSeconds:
          json['durationSeconds'] is num
              ? (json['durationSeconds'] as num).toInt()
              : null,
      platform: json['platform']?.toString(),
      playedAt: _parseDateTime(json['playedAt']) ?? DateTime.now(),
    );
  }
}

/// 在线平台能力

/// 在线搜索曲目（来自网易云）
class OnlineTrack {
  const OnlineTrack({
    required this.platform,
    required this.songId,
    required this.title,
    required this.artistName,
    this.albumTitle = '',
    this.coverUrl = '',
    this.thumbUrl = '',
    this.durationSeconds,
    this.quality,

    this.extra = const {},
  });

  final String platform;
  final String songId;
  final String title;
  final String artistName;
  final String albumTitle;
  final String coverUrl;

  /// 图片来源平台提供的缩略位地址，缺失时展示层回退 `coverUrl`。
  final String thumbUrl;
  final int? durationSeconds;
  final String? quality;

  final Map<String, dynamic> extra;

  /// 列表与封面格子用的展示地址：优先平台缩放图，缺省回退原图。
  String get listCoverUrl {
    final thumb = thumbUrl.trim();
    return thumb.isEmpty ? coverUrl : thumb;
  }

  String get durationText {
    if (durationSeconds == null || durationSeconds! <= 0) return '';
    final m = durationSeconds! ~/ 60;
    final s = durationSeconds! % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  factory OnlineTrack.fromJson(Map<String, dynamic> json) {
    final extra =
        json['extra'] is Map
            ? Map<String, dynamic>.from(json['extra'] as Map)
            : const <String, dynamic>{};
    return OnlineTrack(
      platform: json['platform']?.toString() ?? '',
      songId: json['songId']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      artistName: json['artistName']?.toString() ?? '',
      albumTitle: json['albumTitle']?.toString() ?? '',
      coverUrl: json['coverUrl']?.toString() ?? '',
      thumbUrl: json['thumbUrl']?.toString() ?? '',
      durationSeconds: _nullableInt(json['durationSeconds']),
      quality: json['quality']?.toString(),

      extra: extra,
    );
  }
}

/// 外部平台每日推荐歌曲。
class DailyRecommendedTracks {
  const DailyRecommendedTracks({
    required this.platform,
    required this.recommendationDate,
    required this.tracks,
  });

  final String platform;
  final DateTime recommendationDate;
  final List<OnlineTrack> tracks;

  String get coverUrl => tracks
      .map((track) => track.coverUrl.trim())
      .firstWhere((url) => url.isNotEmpty, orElse: () => '');

  /// 格子用的展示地址：取首曲目的缩放封面，缺省回退原图。
  String get listCoverUrl => tracks
      .map((track) => track.listCoverUrl.trim())
      .firstWhere((url) => url.isNotEmpty, orElse: () => '');

  factory DailyRecommendedTracks.fromJson(Map<String, dynamic> json) {
    return DailyRecommendedTracks(
      platform: json['platform']?.toString() ?? '',
      recommendationDate:
          DateTime.tryParse(json['recommendationDate']?.toString() ?? '') ??
          DateTime.now(),
      tracks: _asMapList(
        json['tracks'],
      ).map(OnlineTrack.fromJson).toList(growable: false),
    );
  }
}

/// 在线平台歌单
class OnlinePlaylist {
  const OnlinePlaylist({
    required this.platform,
    required this.playlistId,
    required this.name,
    this.description = '',
    this.coverUrl = '',
    this.thumbUrl = '',
    this.trackCount,
    this.ownerName = '',
    this.subscribed = false,
    this.extra = const {},
  });

  final String platform;
  final String playlistId;
  final String name;
  final String description;
  final String coverUrl;

  /// 图片来源平台提供的缩略位地址，缺失时展示层回退 `coverUrl`。
  final String thumbUrl;
  final int? trackCount;
  final String ownerName;
  final bool subscribed;
  final Map<String, dynamic> extra;

  factory OnlinePlaylist.fromJson(Map<String, dynamic> json) => OnlinePlaylist(
    platform: json['platform']?.toString() ?? '',
    playlistId: json['playlistId']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    description: json['description']?.toString() ?? '',
    coverUrl: json['coverUrl']?.toString() ?? '',
    thumbUrl: json['thumbUrl']?.toString() ?? '',
    trackCount: _nullableInt(json['trackCount']),
    ownerName: json['ownerName']?.toString() ?? '',
    subscribed: _asBool(json['subscribed']),
    extra: _asMap(json['extra']),
  );
}

/// 本地和在线音乐统一最近播放记录。

class MusicPlatformCapabilities {
  const MusicPlatformCapabilities({
    this.search = false,
    this.playlists = false,
    this.likedTracks = false,
    this.lyrics = false,
    this.dailyRecommendations = false,
    this.qualityLevels = const [],
  });

  final bool search;
  final bool playlists;
  final bool likedTracks;
  final bool lyrics;
  final bool dailyRecommendations;
  final List<String> qualityLevels;

  factory MusicPlatformCapabilities.fromJson(Map<String, dynamic> json) =>
      MusicPlatformCapabilities(
        search: _asBool(json['search']),
        playlists: _asBool(json['playlists']),
        likedTracks: _asBool(json['likedTracks']),
        lyrics: _asBool(json['lyrics']),
        dailyRecommendations: _asBool(json['dailyRecommendations']),
        qualityLevels:
            json['qualityLevels'] is List
                ? (json['qualityLevels'] as List)
                    .map((item) => item.toString())
                    .toList()
                : const [],
      );
}

/// QR 登录会话
class QrLoginSession {
  const QrLoginSession({
    required this.loginKey,
    this.qrUrl,
    this.qrImageBase64,
  });

  final String loginKey;
  final String? qrUrl;
  final String? qrImageBase64;

  factory QrLoginSession.fromJson(Map<String, dynamic> json) => QrLoginSession(
    loginKey: json['loginKey']?.toString() ?? '',
    qrUrl: json['qrUrl']?.toString(),
    qrImageBase64: json['qrImageBase64']?.toString(),
  );
}

/// QR 登录状态
class QrLoginStatus {
  const QrLoginStatus({required this.status, this.userInfo});

  final String status;
  final PlatformUserInfo? userInfo;

  factory QrLoginStatus.fromJson(Map<String, dynamic> json) {
    final raw = json['userInfo'];
    return QrLoginStatus(
      status: json['status']?.toString() ?? '',
      userInfo:
          raw is Map
              ? PlatformUserInfo.fromJson(Map<String, dynamic>.from(raw))
              : null,
    );
  }
}

/// 平台用户信息
class PlatformUserInfo {
  const PlatformUserInfo({
    required this.platform,
    this.userId = '',
    this.nickname = '',
    this.avatarUrl = '',
    this.vip = false,
  });

  final String platform;
  final String userId;
  final String nickname;
  final String avatarUrl;
  final bool vip;

  factory PlatformUserInfo.fromJson(Map<String, dynamic> json) =>
      PlatformUserInfo(
        platform: json['platform']?.toString() ?? '',
        userId: json['userId']?.toString() ?? '',
        nickname: json['nickname']?.toString() ?? '',
        avatarUrl: json['avatarUrl']?.toString() ?? '',
        vip: json['vip'] == true,
      );
}

/// 在线平台连接状态
class MusicPlatformStatus {
  const MusicPlatformStatus({
    required this.platform,
    required this.displayName,
    required this.enabled,
    required this.connected,
    required this.capabilities,
    this.userInfo,
    this.lastVerifiedAt,
    this.recoverableErrors = const [],
  });

  final String platform;
  final String displayName;
  final bool enabled;
  final bool connected;
  final PlatformUserInfo? userInfo;
  final MusicPlatformCapabilities capabilities;
  final DateTime? lastVerifiedAt;
  final List<String> recoverableErrors;

  factory MusicPlatformStatus.fromJson(Map<String, dynamic> json) {
    final rawUserInfo = json['userInfo'];
    return MusicPlatformStatus(
      platform: json['platform']?.toString() ?? '',
      displayName: json['displayName']?.toString() ?? '',
      enabled: _asBool(json['enabled']),
      connected: _asBool(json['connected']),
      userInfo:
          rawUserInfo is Map
              ? PlatformUserInfo.fromJson(
                Map<String, dynamic>.from(rawUserInfo),
              )
              : null,
      capabilities: MusicPlatformCapabilities.fromJson(
        _asMap(json['capabilities']),
      ),
      lastVerifiedAt: _parseDateTime(json['lastVerifiedAt']),
      recoverableErrors:
          json['recoverableErrors'] is List
              ? (json['recoverableErrors'] as List)
                  .map((item) => item.toString())
                  .toList()
              : const [],
    );
  }
}

/// 音乐曲库分页结果，与后端 PageResponse 对齐。
