import 'package:omninest/features/music/domain/music_cover_paths.dart';
import 'package:omninest/features/music/domain/music_models.dart';

/// 音乐内容来源平台。
enum MusicPlatform {
  local('local'),
  netease('netease');

  const MusicPlatform(this.apiValue);

  final String apiValue;

  /// 将后端平台标识转换为类型安全枚举。
  static MusicPlatform fromApiValue(String value) {
    return tryFromApiValue(value) ??
        (throw FormatException('不支持的音乐平台: $value'));
  }

  /// 安全解析后端平台标识；遇到未知平台返回 null，避免在 UI 构建阶段抛出未捕获异常。
  static MusicPlatform? tryFromApiValue(String value) {
    final normalized = value.trim().toLowerCase();
    for (final platform in MusicPlatform.values) {
      if (platform.apiValue == normalized) {
        return platform;
      }
    }
    return null;
  }
}

/// 可播放音乐的来源引用。
sealed class MusicPlayableRef {
  const MusicPlayableRef();

  /// 用于缓存、队列和进度的稳定标识。
  String get playableKey;
}

/// 本地曲库引用。
final class LocalMusicRef extends MusicPlayableRef {
  const LocalMusicRef(this.trackId);

  final String trackId;

  @override
  String get playableKey => 'local:$trackId';
}

/// 外部平台曲目引用。
final class OnlineMusicRef extends MusicPlayableRef {
  const OnlineMusicRef({required this.platform, required this.songId});

  final MusicPlatform platform;
  final String songId;

  @override
  String get playableKey => 'online:${platform.apiValue}:$songId';
}

/// 统一可播放音乐对象。
class MusicPlayableItem {
  const MusicPlayableItem({
    required this.ref,
    required this.track,
    this.lyricsLoadFailed = false,
  });

  /// 从本地曲库曲目创建可播放对象。
  factory MusicPlayableItem.local(MusicTrack track) {
    return MusicPlayableItem(ref: LocalMusicRef(track.id), track: track);
  }

  /// 从外部平台搜索结果创建可播放对象。
  factory MusicPlayableItem.online(
    OnlineTrack onlineTrack, {
    String format = 'AUDIO',
  }) {
    final platform = MusicPlatform.fromApiValue(onlineTrack.platform);
    final ref = OnlineMusicRef(platform: platform, songId: onlineTrack.songId);
    return MusicPlayableItem(
      ref: ref,
      track: MusicTrack(
        id: ref.playableKey,
        fileNodeId: '',
        title: onlineTrack.title,
        artistName: onlineTrack.artistName,
        albumTitle: onlineTrack.albumTitle,
        format: format,
        favorite: false,
        durationSeconds: onlineTrack.durationSeconds,
        coverUrl: onlineTrack.coverUrl,
        coverThumbUrl:
            onlineTrack.thumbUrl.isEmpty ? null : onlineTrack.thumbUrl,
      ),
    );
  }

  /// 从播放队列缓存快照恢复类型化可播放对象。
  factory MusicPlayableItem.fromQueueJson(Map<String, dynamic> json) {
    final playableKey = json['playableKey']?.toString() ?? '';
    final title = json['title']?.toString() ?? '';
    if (title.isEmpty) {
      throw const FormatException('播放队列曲目标题为空');
    }
    final track = MusicTrack(
      id: playableKey,
      fileNodeId: '',
      title: title,
      artistName: json['artistName']?.toString() ?? '',
      albumTitle: json['albumTitle']?.toString() ?? '',
      format: json['format']?.toString() ?? 'AUDIO',
      favorite: false,
      durationSeconds: _queueNullableInt(json['durationSeconds']),
      coverUrl: json['coverUrl']?.toString(),
    );
    if (playableKey.startsWith('local:')) {
      final trackId = playableKey.substring('local:'.length);
      if (trackId.isEmpty) {
        throw const FormatException('本地播放队列曲目标识为空');
      }
      return MusicPlayableItem(
        ref: LocalMusicRef(trackId),
        track: track.copyWithQueueIdentity(trackId),
      );
    }
    final parts = playableKey.split(':');
    if (parts.length != 3 || parts[0] != 'online' || parts[2].isEmpty) {
      throw FormatException('播放队列曲目标识格式不正确: $playableKey');
    }
    return MusicPlayableItem(
      ref: OnlineMusicRef(
        platform: MusicPlatform.fromApiValue(parts[1]),
        songId: parts[2],
      ),
      track: track,
    );
  }

  final MusicPlayableRef ref;

  /// 兼容现有展示组件的曲目信息投影。
  final MusicTrack track;

  /// 运行时歌词补拉失败标记：仅用于播放页空歌词区分「加载失败」与「暂无」，
  /// 不入队列快照，恢复后按需重新补拉。
  final bool lyricsLoadFailed;

  String get playableKey => ref.playableKey;

  /// 是否属于本地曲库曲目（仅本地曲目拥有服务端 UUID，支持编辑、刮削、加入本地歌单与本地收藏）。
  bool get isLocal => ref is LocalMusicRef;

  /// 是否属于外部在线平台曲目。
  bool get isOnline => ref is OnlineMusicRef;

  MusicPlayableItem copyWith({MusicTrack? track, bool? lyricsLoadFailed}) {
    return MusicPlayableItem(
      ref: ref,
      track: track ?? this.track,
      lyricsLoadFailed: lyricsLoadFailed ?? this.lyricsLoadFailed,
    );
  }

  /// 转换为不包含凭据和临时播放地址的队列快照。
  ///
  /// 内嵌封面地址（data URL）按曲带几百 KB，会把本地快照与远端上报撑成 MB 级
  /// 并在主 isolate 解析；这类地址不入快照，恢复后由曲库投影回填。
  Map<String, dynamic> toQueueJson() {
    return <String, dynamic>{
      'playableKey': playableKey,
      'title': track.title,
      'artistName': track.artistName,
      'albumTitle': track.albumTitle,
      'coverUrl': _snapshotCoverUrl(track.coverUrl),
      'durationSeconds': track.durationSeconds,
      'format': track.format,
    };
  }
}

String _snapshotCoverUrl(String? coverUrl) {
  final url = coverUrl?.trim() ?? '';
  if (url.isEmpty || isInlineCoverDataUrl(url)) {
    return '';
  }
  return url;
}

/// 播放队列来源类型。
enum MusicQueueSourceKind { library, playlist, album, artist, transient }

/// 播放队列来源引用，用于展示与跨设备按来源重建队列。
class MusicQueueSource {
  const MusicQueueSource({
    this.kind = MusicQueueSourceKind.transient,
    this.id,
    this.title,
    this.platforms,
  });

  /// 无明确来源：窗口快照即全部内容。
  static const MusicQueueSource transient = MusicQueueSource();

  final MusicQueueSourceKind kind;
  final String? id;

  /// 来源展示名（歌单/专辑/歌手名），诊断与可选 UI 副标题用。
  final String? title;

  /// 仅 library 来源：参与混合队列的来源平台标识集合。
  final List<String>? platforms;

  /// 纯本地曲库来源（支持惰性续页）。
  factory MusicQueueSource.localLibrary() {
    return const MusicQueueSource(
      kind: MusicQueueSourceKind.library,
      platforms: <String>['local'],
    );
  }

  /// 判断来源是否可重建（transient 不可重建）。
  bool get rebuildable => kind != MusicQueueSourceKind.transient;

  /// 判断是否为纯本地 library 来源（可续页）。
  bool get isPureLocalLibrary =>
      kind == MusicQueueSourceKind.library &&
      (platforms == null ||
          platforms!.every((platform) => platform == 'local'));

  String get identityKey =>
      '${kind.name}|${id ?? ''}|${(platforms ?? const <String>[]).join(',')}';

  factory MusicQueueSource.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return MusicQueueSource.transient;
    }
    final kind = switch (json['kind']?.toString()) {
      'library' => MusicQueueSourceKind.library,
      'playlist' => MusicQueueSourceKind.playlist,
      'album' => MusicQueueSourceKind.album,
      'artist' => MusicQueueSourceKind.artist,
      _ => MusicQueueSourceKind.transient,
    };
    final rawPlatforms = json['platforms'];
    final platforms =
        rawPlatforms is List && rawPlatforms.isNotEmpty
            ? List<String>.unmodifiable(
              rawPlatforms.map((platform) => platform.toString()),
            )
            : null;
    return MusicQueueSource(
      kind: kind,
      id: json['id']?.toString(),
      title: json['title']?.toString(),
      platforms: platforms,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'kind': kind.name,
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (platforms != null && kind == MusicQueueSourceKind.library)
        'platforms': platforms,
    };
  }
}

/// 可跨设备恢复的播放队列快照。
class MusicPlaybackQueueSnapshot {
  const MusicPlaybackQueueSnapshot({
    this.items = const <MusicPlayableItem>[],
    this.currentIndex = -1,
    this.repeatMode = 'off',
    this.shuffleEnabled = false,
    this.source = MusicQueueSource.transient,
    this.truncated = false,
    this.updatedAt,
  });

  factory MusicPlaybackQueueSnapshot.fromJson(Map<String, dynamic> json) {
    final items = <MusicPlayableItem>[];
    final rawItems = json['items'];
    if (rawItems is List) {
      for (final rawItem in rawItems) {
        if (rawItem is! Map) {
          continue;
        }
        try {
          items.add(
            MusicPlayableItem.fromQueueJson(
              rawItem.map((key, value) => MapEntry(key.toString(), value)),
            ),
          );
        } on FormatException {
          continue;
        }
      }
    }
    final rawIndex = _queueNullableInt(json['currentIndex']) ?? -1;
    final currentIndex =
        items.isEmpty ? -1 : rawIndex.clamp(0, items.length - 1).toInt();
    final repeatMode = switch (json['repeatMode']?.toString()) {
      'all' => 'all',
      'one' => 'one',
      _ => 'off',
    };
    final rawSource = json['source'];
    return MusicPlaybackQueueSnapshot(
      items: List<MusicPlayableItem>.unmodifiable(items),
      currentIndex: currentIndex,
      repeatMode: repeatMode,
      shuffleEnabled: json['shuffleEnabled'] == true,
      source: MusicQueueSource.fromJson(
        rawSource is Map
            ? rawSource.map((key, value) => MapEntry(key.toString(), value))
            : null,
      ),
      truncated: json['truncated'] == true,
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? ''),
    );
  }

  final List<MusicPlayableItem> items;
  final int currentIndex;
  final String repeatMode;
  final bool shuffleEnabled;
  final MusicQueueSource source;
  final bool truncated;
  final DateTime? updatedAt;

  MusicPlayableItem? get currentItem =>
      currentIndex >= 0 && currentIndex < items.length
          ? items[currentIndex]
          : null;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'items': items.map((item) => item.toQueueJson()).toList(growable: false),
      'currentIndex': currentIndex,
      'repeatMode': repeatMode,
      'shuffleEnabled': shuffleEnabled,
      'source': source.toJson(),
      'truncated': truncated,
    };
  }

  Map<String, dynamic> toCacheJson() {
    return <String, dynamic>{
      ...toJson(),
      if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
    };
  }
}

int? _queueNullableInt(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse(value?.toString() ?? '');
}

extension on MusicTrack {
  MusicTrack copyWithQueueIdentity(String id) {
    return MusicTrack(
      id: id,
      fileNodeId: fileNodeId,
      title: title,
      artistName: artistName,
      albumTitle: albumTitle,
      format: format,
      favorite: favorite,
      durationSeconds: durationSeconds,
      bitrate: bitrate,
      sampleRate: sampleRate,
      fileSize: fileSize,
      lyricsRaw: lyricsRaw,
      coverUrl: coverUrl,
      updatedAt: updatedAt,
    );
  }
}
