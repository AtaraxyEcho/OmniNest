/// 音乐曲目排序字段（对齐 Spotify / Apple Music / Navidrome 主流维度）。
enum MusicTrackSortField { added, title, artist, album, duration }

/// 曲目排序默认方向。
extension MusicTrackSortFieldDefaults on MusicTrackSortField {
  /// 最近添加与时长默认降序（最新 / 最长优先），文本维度默认 A→Z 升序。
  bool get defaultAscending => switch (this) {
    MusicTrackSortField.added => false,
    MusicTrackSortField.title => true,
    MusicTrackSortField.artist => true,
    MusicTrackSortField.album => true,
    MusicTrackSortField.duration => false,
  };
}

/// 不可变排序规格（字段 + 升/降序方向）。
class MusicTrackSortSpec {
  const MusicTrackSortSpec({
    this.field = MusicTrackSortField.added,
    this.ascending = false,
  });

  final MusicTrackSortField field;
  final bool ascending;

  /// 点击已有字段时翻转方向，点击新字段时采用该字段的主流默认方向。
  MusicTrackSortSpec toggleOrSelect(MusicTrackSortField next) {
    if (next == field) {
      return MusicTrackSortSpec(field: field, ascending: !ascending);
    }
    return MusicTrackSortSpec(field: next, ascending: next.defaultAscending);
  }

  /// 仅切换当前字段的升/降序方向。
  MusicTrackSortSpec flipped() =>
      MusicTrackSortSpec(field: field, ascending: !ascending);

  /// 映射为后端 `/api/v1/music/tracks?sort=` 白名单查询参数。
  String get apiSortParam {
    final column = switch (field) {
      MusicTrackSortField.added => 'createdAt',
      MusicTrackSortField.title => 'title',
      MusicTrackSortField.artist => 'artistName',
      MusicTrackSortField.album => 'albumTitle',
      MusicTrackSortField.duration => 'durationSeconds',
    };
    return '$column,${ascending ? 'asc' : 'desc'}';
  }

  @override
  bool operator ==(Object other) =>
      other is MusicTrackSortSpec &&
      other.field == field &&
      other.ascending == ascending;

  @override
  int get hashCode => Object.hash(field, ascending);
}

/// 音乐曲目统一排序器（三端桌面/平板/手机共用）：
/// - 支持 5 个主流字段与升/降序切换；
/// - 缺失值（空艺人、空专辑、占位未知值、0 时长）无论升降序一律沉底，避免污染顶部列表；
/// - 文本比较采用自然数字序（如 `Track 2` 排在 `Track 10` 前）且忽略大小写；
/// - 艺人/专辑自带主流二级联动键（专辑按 碟号→曲序→标题，艺人按 专辑→碟号→曲序→标题）并以原始索引保底稳定性。
List<T> sortMusicEntries<T>(
  Iterable<T> entries, {
  required MusicTrackSortSpec spec,
  required String Function(T entry) titleOf,
  required String Function(T entry) artistOf,
  required String Function(T entry) albumOf,
  required int? Function(T entry) durationSecondsOf,
  int? Function(T entry)? discNumberOf,
  int? Function(T entry)? trackNumberOf,
}) {
  final indexed = <_IndexedSortEntry<T>>[
    for (final (index, value) in entries.indexed)
      _IndexedSortEntry<T>(
        index: index,
        value: value,
        title: _normalizeSortText(titleOf(value)),
        artist: _normalizeSortText(artistOf(value)),
        album: _normalizeSortText(albumOf(value)),
        durationSeconds: _normalizePositiveInt(durationSecondsOf(value)),
        discNumber: _normalizePositiveInt(discNumberOf?.call(value)),
        trackNumber: _normalizePositiveInt(trackNumberOf?.call(value)),
      ),
  ];

  if (indexed.length <= 1) {
    return indexed.map((item) => item.value).toList(growable: false);
  }

  final direction = spec.ascending ? 1 : -1;

  indexed.sort((a, b) {
    int cmp;
    switch (spec.field) {
      case MusicTrackSortField.added:
        // 原始输入已按后端/平台默认倒序排列（最新在前），降序保原序、升序反转。
        cmp =
            spec.ascending
                ? b.index.compareTo(a.index)
                : a.index.compareTo(b.index);
        return cmp;
      case MusicTrackSortField.title:
        cmp = _compareNullableText(a.title, b.title, direction);
        if (cmp != 0) return cmp;
        cmp = _compareNullableText(a.artist, b.artist, 1);
        if (cmp != 0) return cmp;
        cmp = _compareNullableText(a.album, b.album, 1);
        if (cmp != 0) return cmp;
        return a.index.compareTo(b.index);
      case MusicTrackSortField.artist:
        cmp = _compareNullableText(a.artist, b.artist, direction);
        if (cmp != 0) return cmp;
        cmp = _compareNullableText(a.album, b.album, 1);
        if (cmp != 0) return cmp;
        cmp = _compareAlbumTrackOrder(a, b);
        if (cmp != 0) return cmp;
        return a.index.compareTo(b.index);
      case MusicTrackSortField.album:
        cmp = _compareNullableText(a.album, b.album, direction);
        if (cmp != 0) return cmp;
        cmp = _compareAlbumTrackOrder(a, b);
        if (cmp != 0) return cmp;
        return a.index.compareTo(b.index);
      case MusicTrackSortField.duration:
        cmp = _compareNullableInt(
          a.durationSeconds,
          b.durationSeconds,
          direction,
        );
        if (cmp != 0) return cmp;
        cmp = _compareNullableText(a.title, b.title, 1);
        if (cmp != 0) return cmp;
        return a.index.compareTo(b.index);
    }
  });

  return indexed.map((item) => item.value).toList(growable: false);
}

int _compareAlbumTrackOrder<T>(_IndexedSortEntry<T> a, _IndexedSortEntry<T> b) {
  final disc = _compareNullableInt(a.discNumber, b.discNumber, 1);
  if (disc != 0) return disc;
  final track = _compareNullableInt(a.trackNumber, b.trackNumber, 1);
  if (track != 0) return track;
  return _compareNullableText(a.title, b.title, 1);
}

int _compareNullableText(String? a, String? b, int direction) {
  if (a == null && b == null) return 0;
  if (a == null) return 1;
  if (b == null) return -1;
  return compareNaturalText(a, b) * direction;
}

int _compareNullableInt(int? a, int? b, int direction) {
  if (a == null && b == null) return 0;
  if (a == null) return 1;
  if (b == null) return -1;
  return a.compareTo(b) * direction;
}

/// 自然序文本比较（大小写无关，连续数字按数值大小比较，避免 `Track 10` 排在 `Track 2` 之前）。
int compareNaturalText(String left, String right) {
  final a = left.toLowerCase();
  final b = right.toLowerCase();
  var ia = 0;
  var ib = 0;
  while (ia < a.length && ib < b.length) {
    final ca = a.codeUnitAt(ia);
    final cb = b.codeUnitAt(ib);
    final da = _isAsciiDigit(ca);
    final db = _isAsciiDigit(cb);
    if (da && db) {
      final startA = ia;
      while (ia < a.length && _isAsciiDigit(a.codeUnitAt(ia))) {
        ia++;
      }
      final startB = ib;
      while (ib < b.length && _isAsciiDigit(b.codeUnitAt(ib))) {
        ib++;
      }
      final numCmp = _compareDigitRuns(
        a.substring(startA, ia),
        b.substring(startB, ib),
      );
      if (numCmp != 0) return numCmp;
      continue;
    }
    if (ca != cb) {
      return ca.compareTo(cb);
    }
    ia++;
    ib++;
  }
  return a.length.compareTo(b.length);
}

bool _isAsciiDigit(int codeUnit) => codeUnit >= 0x30 && codeUnit <= 0x39;

int _compareDigitRuns(String a, String b) {
  final trimmedA = _stripLeadingZeros(a);
  final trimmedB = _stripLeadingZeros(b);
  if (trimmedA.length != trimmedB.length) {
    return trimmedA.length.compareTo(trimmedB.length);
  }
  final valueCmp = trimmedA.compareTo(trimmedB);
  if (valueCmp != 0) return valueCmp;
  // 数值相等时保留位数短者在前的确定性次序（如 `2` 在 `02` 前）。
  return a.length.compareTo(b.length);
}

String _stripLeadingZeros(String digits) {
  var i = 0;
  while (i < digits.length - 1 && digits.codeUnitAt(i) == 0x30) {
    i++;
  }
  return digits.substring(i);
}

const Set<String> _placeholderMetadata = <String>{
  '—',
  '-',
  'unknown artist',
  'unknown album',
  '未知艺人',
  '未知艺术家',
  '未知专辑',
};

String? _normalizeSortText(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  if (_placeholderMetadata.contains(trimmed.toLowerCase())) return null;
  return trimmed;
}

int? _normalizePositiveInt(int? value) =>
    value != null && value > 0 ? value : null;

class _IndexedSortEntry<T> {
  const _IndexedSortEntry({
    required this.index,
    required this.value,
    required this.title,
    required this.artist,
    required this.album,
    required this.durationSeconds,
    required this.discNumber,
    required this.trackNumber,
  });

  final int index;
  final T value;
  final String? title;
  final String? artist;
  final String? album;
  final int? durationSeconds;
  final int? discNumber;
  final int? trackNumber;
}
