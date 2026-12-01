import 'package:omninest/features/music/data/music_api.dart';
import 'package:omninest/features/music/domain/music_models.dart';

/// 分页聚合拉取曲目的安全上限，避免超大歌单/歌手无界拉取。
const int kMusicPagedAggregateMaxTracks = 1000;
const int _kMusicAggregatePageSize = 100;

/// 依次拉取分页曲目并按曲目 id 去重聚合，最多收集 [maxTracks] 首。
Future<List<MusicTrack>> fetchAllMusicTracksPaged(
  Future<MusicPagedResult<MusicTrack>> Function({int page, int size})
  fetchPage, {
  int pageSize = _kMusicAggregatePageSize,
  int maxTracks = kMusicPagedAggregateMaxTracks,
}) async {
  final collected = <MusicTrack>[];
  final seen = <String>{};
  var page = 0;
  while (collected.length < maxTracks) {
    final result = await fetchPage(page: page, size: pageSize);
    var added = 0;
    for (final track in result.items) {
      if (seen.add(track.id)) {
        collected.add(track);
        added++;
        if (collected.length >= maxTracks) {
          break;
        }
      }
    }
    if (!result.hasMore || result.items.isEmpty || added == 0) {
      break;
    }
    page++;
  }
  return collected;
}

/// 分页聚合拉取歌单曲目（最多 [maxTracks] 首）。
Future<List<MusicTrack>> fetchAllPlaylistTracks(
  MusicApi api,
  String playlistId, {
  int maxTracks = kMusicPagedAggregateMaxTracks,
}) => fetchAllMusicTracksPaged(
  ({int page = 0, int size = _kMusicAggregatePageSize}) =>
      api.playlistTracksPage(playlistId, page: page, size: size),
  maxTracks: maxTracks,
);

/// 分页聚合拉取专辑曲目（最多 [maxTracks] 首）。
Future<List<MusicTrack>> fetchAllAlbumTracks(
  MusicApi api,
  String albumId, {
  int maxTracks = kMusicPagedAggregateMaxTracks,
}) => fetchAllMusicTracksPaged(
  ({int page = 0, int size = _kMusicAggregatePageSize}) =>
      api.albumTracksPage(albumId, page: page, size: size),
  maxTracks: maxTracks,
);

/// 分页聚合拉取歌手曲目（最多 [maxTracks] 首）。
Future<List<MusicTrack>> fetchAllArtistTracks(
  MusicApi api,
  String artistId, {
  int maxTracks = kMusicPagedAggregateMaxTracks,
}) => fetchAllMusicTracksPaged(
  ({int page = 0, int size = _kMusicAggregatePageSize}) =>
      api.artistTracksPage(artistId, page: page, size: size),
  maxTracks: maxTracks,
);
