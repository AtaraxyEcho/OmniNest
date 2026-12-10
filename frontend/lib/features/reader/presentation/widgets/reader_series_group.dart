import 'package:omninest/features/reader/domain/reader_models.dart';

double _progressFraction(double? value) {
  final raw = value ?? 0;
  if (raw.isNaN || raw <= 0) return 0;
  return (raw > 1 ? raw / 100 : raw).clamp(0.0, 1.0).toDouble();
}

/// 一组书架展示项；系列卷合并后仍保留完整卷列表供数量与排序显示。
class ReaderSeriesGroup {
  const ReaderSeriesGroup({required this.item, required this.volumes});

  final ReaderItem item;
  final List<ReaderItem> volumes;

  bool get isFolded => volumes.length > 1;
}

/// 仅在未搜索的网格或首页书轨中折叠至少两卷的同系列条目。
///
/// 系列名是用户可编辑的结构化元数据，因此只按其精确值分组，不推断书名关系。
List<ReaderSeriesGroup> groupReaderSeries(Iterable<ReaderItem> items) {
  final source = items.toList(growable: false);
  final bySeries = <String, List<ReaderItem>>{};
  for (final item in source) {
    if (!item.isDisplayedAsComic) continue;
    final series = item.seriesName?.trim();
    if (series != null && series.isNotEmpty) {
      bySeries.putIfAbsent(series, () => <ReaderItem>[]).add(item);
    }
  }

  final emitted = <String>{};
  final groups = <ReaderSeriesGroup>[];
  for (final item in source) {
    if (!item.isDisplayedAsComic) {
      groups.add(ReaderSeriesGroup(item: item, volumes: <ReaderItem>[item]));
      continue;
    }
    final series = item.seriesName?.trim();
    final volumes = series == null ? null : bySeries[series];
    if (series == null ||
        series.isEmpty ||
        volumes == null ||
        volumes.length < 2) {
      groups.add(ReaderSeriesGroup(item: item, volumes: <ReaderItem>[item]));
      continue;
    }
    if (!emitted.add(series)) continue;
    final sorted = List<ReaderItem>.of(volumes)..sort((a, b) {
      final aVolume = a.volumeNumber;
      final bVolume = b.volumeNumber;
      if (aVolume == null && bVolume != null) return 1;
      if (aVolume != null && bVolume == null) return -1;
      final byVolume = (aVolume ?? 0).compareTo(bVolume ?? 0);
      return byVolume != 0 ? byVolume : a.title.compareTo(b.title);
    });
    final representative = sorted.firstWhere(
      (volume) => _progressFraction(volume.progressPercent) < 1,
      orElse: () => sorted.first,
    );
    groups.add(ReaderSeriesGroup(item: representative, volumes: sorted));
  }
  return groups;
}
