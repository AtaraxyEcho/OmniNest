import 'dart:convert';

import 'package:omninest/features/reader/domain/reader_item.dart';
import 'package:omninest/features/reader/domain/reader_stats.dart';

/// 将系列名编码为与后端 `ReaderSeriesService.encodeSeriesKey` 一致的 URL-safe Base64 路由键。
String encodeReaderSeriesKey(String seriesName) {
  final bytes = utf8.encode(seriesName.trim());
  return base64Url.encode(bytes).replaceAll('=', '');
}

/// 尝试将路由键还原为系列名，解码失败时回落原串。
String decodeReaderSeriesKey(String seriesKey) {
  final trimmed = seriesKey.trim();
  if (trimmed.isEmpty) return '';
  try {
    final normalized = base64Url.normalize(trimmed);
    final decoded = utf8.decode(base64Url.decode(normalized)).trim();
    return decoded.isEmpty ? trimmed : decoded;
  } on Object {
    return trimmed;
  }
}

/// 单次阅读会话记录。
class ReaderSessionRecord {
  const ReaderSessionRecord({
    required this.id,
    required this.startedAt,
    this.endedAt,
    required this.durationSeconds,
  });

  factory ReaderSessionRecord.fromJson(Map<String, dynamic> json) {
    return ReaderSessionRecord(
      id: json['id']?.toString() ?? '',
      startedAt: _parseTime(json['startedAt']) ?? DateTime.now(),
      endedAt: _parseTime(json['endedAt']),
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int durationSeconds;
}

/// 单书阅读活动报告。
class ReaderItemActivity {
  const ReaderItemActivity({
    required this.itemId,
    required this.totalDurationSeconds,
    required this.sessionCount,
    required this.avgSessionSeconds,
    this.firstReadAt,
    this.lastReadAt,
    this.dailyMinutes = const <ReaderDailyMinutes>[],
    this.recentSessions = const <ReaderSessionRecord>[],
  });

  factory ReaderItemActivity.empty(String itemId) => ReaderItemActivity(
    itemId: itemId,
    totalDurationSeconds: 0,
    sessionCount: 0,
    avgSessionSeconds: 0,
  );

  factory ReaderItemActivity.fromJson(Map<String, dynamic> json) {
    final rawDaily = json['dailyMinutes'];
    final rawSessions = json['recentSessions'];
    return ReaderItemActivity(
      itemId: json['itemId']?.toString() ?? '',
      totalDurationSeconds: (json['totalDurationSeconds'] as num?)?.toInt() ?? 0,
      sessionCount: (json['sessionCount'] as num?)?.toInt() ?? 0,
      avgSessionSeconds: (json['avgSessionSeconds'] as num?)?.toInt() ?? 0,
      firstReadAt: _parseTime(json['firstReadAt']),
      lastReadAt: _parseTime(json['lastReadAt']),
      dailyMinutes:
          rawDaily is List
              ? rawDaily
                  .whereType<Map>()
                  .map(
                    (e) => ReaderDailyMinutes.fromJson(
                      Map<String, dynamic>.from(e),
                    ),
                  )
                  .toList(growable: false)
              : const <ReaderDailyMinutes>[],
      recentSessions:
          rawSessions is List
              ? rawSessions
                  .whereType<Map>()
                  .map(
                    (e) => ReaderSessionRecord.fromJson(
                      Map<String, dynamic>.from(e),
                    ),
                  )
                  .toList(growable: false)
              : const <ReaderSessionRecord>[],
    );
  }

  final String itemId;
  final int totalDurationSeconds;
  final int sessionCount;
  final int avgSessionSeconds;
  final DateTime? firstReadAt;
  final DateTime? lastReadAt;
  final List<ReaderDailyMinutes> dailyMinutes;
  final List<ReaderSessionRecord> recentSessions;
}

/// 个人阅读目标与当前实时达成度。
class ReaderReadingGoal {
  const ReaderReadingGoal({
    this.dailyMinutesTarget = 30,
    this.weeklyMinutesTarget = 210,
    this.yearlyBooksTarget = 12,
    this.todayMinutes = 0,
    this.weekMinutes = 0,
    this.yearCompletedBooks = 0,
    this.updatedAt,
  });

  factory ReaderReadingGoal.fromJson(Map<String, dynamic> json) {
    return ReaderReadingGoal(
      dailyMinutesTarget: (json['dailyMinutesTarget'] as num?)?.toInt() ?? 30,
      weeklyMinutesTarget:
          (json['weeklyMinutesTarget'] as num?)?.toInt() ?? 210,
      yearlyBooksTarget: (json['yearlyBooksTarget'] as num?)?.toInt() ?? 12,
      todayMinutes: (json['todayMinutes'] as num?)?.toInt() ?? 0,
      weekMinutes: (json['weekMinutes'] as num?)?.toInt() ?? 0,
      yearCompletedBooks: (json['yearCompletedBooks'] as num?)?.toInt() ?? 0,
      updatedAt: _parseTime(json['updatedAt']),
    );
  }

  final int dailyMinutesTarget;
  final int weeklyMinutesTarget;
  final int yearlyBooksTarget;
  final int todayMinutes;
  final int weekMinutes;
  final int yearCompletedBooks;
  final DateTime? updatedAt;

  double get dailyProgress =>
      dailyMinutesTarget <= 0
          ? 0.0
          : (todayMinutes / dailyMinutesTarget).clamp(0.0, 1.0);

  double get weeklyProgress =>
      weeklyMinutesTarget <= 0
          ? 0.0
          : (weekMinutes / weeklyMinutesTarget).clamp(0.0, 1.0);

  double get yearlyProgress =>
      yearlyBooksTarget <= 0
          ? 0.0
          : (yearCompletedBooks / yearlyBooksTarget).clamp(0.0, 1.0);
}

/// 年度热力图单日数据。
class ReaderHeatmapDay {
  const ReaderHeatmapDay({
    required this.date,
    required this.minutes,
    required this.level,
  });

  factory ReaderHeatmapDay.fromJson(Map<String, dynamic> json) {
    return ReaderHeatmapDay(
      date: DateTime.parse(json['date'].toString()),
      minutes: (json['minutes'] as num?)?.toInt() ?? 0,
      level: ((json['level'] as num?)?.toInt() ?? 0).clamp(0, 4),
    );
  }

  final DateTime date;
  final int minutes;
  final int level;
}

/// 年度 365 天阅读热力图报告。
class ReaderHeatmap {
  const ReaderHeatmap({
    required this.year,
    required this.totalMinutes,
    required this.activeDays,
    required this.completedBooksInYear,
    required this.days,
  });

  factory ReaderHeatmap.empty(int year) => ReaderHeatmap(
    year: year,
    totalMinutes: 0,
    activeDays: 0,
    completedBooksInYear: 0,
    days: const <ReaderHeatmapDay>[],
  );

  factory ReaderHeatmap.fromJson(Map<String, dynamic> json) {
    final rawDays = json['days'];
    return ReaderHeatmap(
      year: (json['year'] as num?)?.toInt() ?? DateTime.now().year,
      totalMinutes: (json['totalMinutes'] as num?)?.toInt() ?? 0,
      activeDays: (json['activeDays'] as num?)?.toInt() ?? 0,
      completedBooksInYear:
          (json['completedBooksInYear'] as num?)?.toInt() ?? 0,
      days:
          rawDays is List
              ? rawDays
                  .whereType<Map>()
                  .map(
                    (e) =>
                        ReaderHeatmapDay.fromJson(Map<String, dynamic>.from(e)),
                  )
                  .toList(growable: false)
              : const <ReaderHeatmapDay>[],
    );
  }

  final int year;
  final int totalMinutes;
  final int activeDays;
  final int completedBooksInYear;
  final List<ReaderHeatmapDay> days;
}

/// 系列索引摘要卡片。
class ReaderSeriesSummary {
  const ReaderSeriesSummary({
    required this.seriesKey,
    required this.seriesName,
    this.authorName,
    this.contentKind = 'TEXT',
    this.volumeCount = 0,
    this.completedVolumeCount = 0,
    this.aggregateProgress = 0.0,
    this.previewCoverUrls = const <String>[],
    this.lastReadAt,
  });

  factory ReaderSeriesSummary.fromJson(Map<String, dynamic> json) {
    final rawCovers = json['previewCoverUrls'];
    return ReaderSeriesSummary(
      seriesKey: json['seriesKey']?.toString() ?? '',
      seriesName: json['seriesName']?.toString() ?? '',
      authorName: _nonEmpty(json['authorName']),
      contentKind: json['contentKind']?.toString() ?? 'TEXT',
      volumeCount: (json['volumeCount'] as num?)?.toInt() ?? 0,
      completedVolumeCount:
          (json['completedVolumeCount'] as num?)?.toInt() ?? 0,
      aggregateProgress:
          ((json['aggregateProgress'] as num?)?.toDouble() ?? 0.0).clamp(
            0.0,
            1.0,
          ),
      previewCoverUrls:
          rawCovers is List
              ? rawCovers
                  .map((e) => e?.toString().trim() ?? '')
                  .where((e) => e.isNotEmpty)
                  .toList(growable: false)
              : const <String>[],
      lastReadAt: _parseTime(json['lastReadAt']),
    );
  }

  final String seriesKey;
  final String seriesName;
  final String? authorName;
  final String contentKind;
  final int volumeCount;
  final int completedVolumeCount;
  final double aggregateProgress;
  final List<String> previewCoverUrls;
  final DateTime? lastReadAt;
}

/// 系列分页结果。
class ReaderSeriesPage {
  const ReaderSeriesPage({
    required this.items,
    required this.page,
    required this.size,
    required this.totalElements,
    required this.totalPages,
  });

  factory ReaderSeriesPage.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return ReaderSeriesPage(
      items:
          rawItems is List
              ? rawItems
                  .whereType<Map>()
                  .map(
                    (e) => ReaderSeriesSummary.fromJson(
                      Map<String, dynamic>.from(e),
                    ),
                  )
                  .toList(growable: false)
              : const <ReaderSeriesSummary>[],
      page: (json['page'] as num?)?.toInt() ?? 0,
      size: (json['size'] as num?)?.toInt() ?? 50,
      totalElements: (json['totalElements'] as num?)?.toInt() ?? 0,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 0,
    );
  }

  final List<ReaderSeriesSummary> items;
  final int page;
  final int size;
  final int totalElements;
  final int totalPages;
}

/// 统一系列详情（含全部有序分卷与一键续读下一卷 ID）。
class ReaderSeriesDetail {
  const ReaderSeriesDetail({
    required this.seriesKey,
    required this.seriesName,
    this.authorName,
    this.contentKind = 'TEXT',
    this.volumeCount = 0,
    this.completedVolumeCount = 0,
    this.aggregateProgress = 0.0,
    this.nextVolumeItemId,
    this.volumes = const <ReaderItem>[],
  });

  factory ReaderSeriesDetail.fromJson(Map<String, dynamic> json) {
    final rawVolumes = json['volumes'];
    return ReaderSeriesDetail(
      seriesKey: json['seriesKey']?.toString() ?? '',
      seriesName: json['seriesName']?.toString() ?? '',
      authorName: _nonEmpty(json['authorName']),
      contentKind: json['contentKind']?.toString() ?? 'TEXT',
      volumeCount: (json['volumeCount'] as num?)?.toInt() ?? 0,
      completedVolumeCount:
          (json['completedVolumeCount'] as num?)?.toInt() ?? 0,
      aggregateProgress:
          ((json['aggregateProgress'] as num?)?.toDouble() ?? 0.0).clamp(
            0.0,
            1.0,
          ),
      nextVolumeItemId: _nonEmpty(json['nextVolumeItemId']),
      volumes:
          rawVolumes is List
              ? rawVolumes
                  .whereType<Map>()
                  .map((e) => ReaderItem.fromJson(Map<String, dynamic>.from(e)))
                  .toList(growable: false)
              : const <ReaderItem>[],
    );
  }

  final String seriesKey;
  final String seriesName;
  final String? authorName;
  final String contentKind;
  final int volumeCount;
  final int completedVolumeCount;
  final double aggregateProgress;
  final String? nextVolumeItemId;
  final List<ReaderItem> volumes;

  ReaderItem? get nextVolume {
    if (volumes.isEmpty) return null;
    if (nextVolumeItemId != null) {
      for (final v in volumes) {
        if (v.id == nextVolumeItemId) return v;
      }
    }
    return volumes.first;
  }
}

String? _nonEmpty(dynamic value) {
  final text = value?.toString().trim();
  return (text == null || text.isEmpty) ? null : text;
}

DateTime? _parseTime(dynamic value) {
  if (value == null || value.toString().isEmpty) return null;
  return DateTime.tryParse(value.toString().replaceFirst(' ', 'T'))?.toLocal();
}
