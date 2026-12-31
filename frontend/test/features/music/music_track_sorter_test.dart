import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/domain/music_track_sorter.dart';

MusicTrack _track({
  required String id,
  required String title,
  String artist = 'Artist',
  String album = 'Album',
  int? duration,
  int? disc,
  int? trackNo,
}) {
  return MusicTrack(
    id: id,
    fileNodeId: 'fn-$id',
    title: title,
    artistName: artist,
    albumTitle: album,
    format: 'FLAC',
    favorite: false,
    durationSeconds: duration,
    discNumber: disc,
    trackNumber: trackNo,
  );
}

List<String> _sortIds(List<MusicTrack> tracks, MusicTrackSortSpec spec) {
  return sortMusicEntries<MusicTrack>(
    tracks,
    spec: spec,
    titleOf: (t) => t.title,
    artistOf: (t) => t.artistName,
    albumOf: (t) => t.albumTitle,
    durationSecondsOf: (t) => t.durationSeconds,
    discNumberOf: (t) => t.discNumber,
    trackNumberOf: (t) => t.trackNumber,
  ).map((t) => t.id).toList();
}

void main() {
  test('默认最近添加排序保留后端原序，切升序则反转', () {
    final tracks = [
      _track(id: 'newest', title: 'Zeta'),
      _track(id: 'middle', title: 'Alpha'),
      _track(id: 'oldest', title: 'Mid'),
    ];

    expect(_sortIds(tracks, const MusicTrackSortSpec()), [
      'newest',
      'middle',
      'oldest',
    ]);
    expect(
      _sortIds(
        tracks,
        const MusicTrackSortSpec(
          field: MusicTrackSortField.added,
          ascending: true,
        ),
      ),
      ['oldest', 'middle', 'newest'],
    );
  });

  test('自然数字排序使 Track 2 排在 Track 10 之前且支持升降序', () {
    final tracks = [
      _track(id: 't10', title: 'Track 10'),
      _track(id: 't2', title: 'Track 2'),
      _track(id: 't1', title: 'track 1'),
    ];

    expect(
      _sortIds(
        tracks,
        const MusicTrackSortSpec(
          field: MusicTrackSortField.title,
          ascending: true,
        ),
      ),
      ['t1', 't2', 't10'],
    );
    expect(
      _sortIds(
        tracks,
        const MusicTrackSortSpec(
          field: MusicTrackSortField.title,
          ascending: false,
        ),
      ),
      ['t10', 't2', 't1'],
    );
  });

  test('空值与未知占位符在升降序下均恒沉底', () {
    final tracks = [
      _track(id: 'empty', title: 'A', album: '', duration: 0),
      _track(id: 'unknown', title: 'B', album: 'Unknown Album', duration: null),
      _track(id: 'alpha', title: 'C', album: 'Alpha', duration: 180),
      _track(id: 'zeta', title: 'D', album: 'Zeta', duration: 300),
    ];

    expect(
      _sortIds(
        tracks,
        const MusicTrackSortSpec(
          field: MusicTrackSortField.album,
          ascending: true,
        ),
      ),
      ['alpha', 'zeta', 'empty', 'unknown'],
    );
    expect(
      _sortIds(
        tracks,
        const MusicTrackSortSpec(
          field: MusicTrackSortField.album,
          ascending: false,
        ),
      ),
      ['zeta', 'alpha', 'empty', 'unknown'],
    );
    expect(
      _sortIds(
        tracks,
        const MusicTrackSortSpec(
          field: MusicTrackSortField.duration,
          ascending: false,
        ),
      ),
      ['zeta', 'alpha', 'empty', 'unknown'],
    );
    expect(
      _sortIds(
        tracks,
        const MusicTrackSortSpec(
          field: MusicTrackSortField.duration,
          ascending: true,
        ),
      ),
      ['alpha', 'zeta', 'empty', 'unknown'],
    );
  });

  test('按专辑与艺人排序自动按碟号与曲序做二级联动', () {
    final tracks = [
      _track(
        id: 'd2-t1',
        title: 'Disc Two Opener',
        artist: 'Aoi',
        album: 'Blue',
        disc: 2,
        trackNo: 1,
      ),
      _track(
        id: 'd1-t3',
        title: 'Alpha Song',
        artist: 'Aoi',
        album: 'Blue',
        disc: 1,
        trackNo: 3,
      ),
      _track(
        id: 'd1-t1',
        title: 'Zeta Intro',
        artist: 'Aoi',
        album: 'Blue',
        disc: 1,
        trackNo: 1,
      ),
    ];

    expect(
      _sortIds(
        tracks,
        const MusicTrackSortSpec(
          field: MusicTrackSortField.album,
          ascending: true,
        ),
      ),
      ['d1-t1', 'd1-t3', 'd2-t1'],
    );
    expect(
      _sortIds(
        tracks,
        const MusicTrackSortSpec(
          field: MusicTrackSortField.artist,
          ascending: true,
        ),
      ),
      ['d1-t1', 'd1-t3', 'd2-t1'],
    );
  });

  test('toggleOrSelect 重复点击翻转方向，切新字段套用主流默认方向', () {
    const initial = MusicTrackSortSpec();
    expect(initial.field, MusicTrackSortField.added);
    expect(initial.ascending, isFalse);

    final flippedAdded = initial.toggleOrSelect(MusicTrackSortField.added);
    expect(flippedAdded.field, MusicTrackSortField.added);
    expect(flippedAdded.ascending, isTrue);

    final byTitle = flippedAdded.toggleOrSelect(MusicTrackSortField.title);
    expect(byTitle.field, MusicTrackSortField.title);
    expect(byTitle.ascending, isTrue);

    final byTitleDesc = byTitle.toggleOrSelect(MusicTrackSortField.title);
    expect(byTitleDesc.ascending, isFalse);

    final byDuration = byTitleDesc.toggleOrSelect(MusicTrackSortField.duration);
    expect(byDuration.field, MusicTrackSortField.duration);
    expect(byDuration.ascending, isFalse);
  });
}
