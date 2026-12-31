import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/data/reader_sync_queue.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';

/// 单书专属阅读活动报告 Provider（含本作累计时长、日分布与最近 20 条会话）。
final readerItemActivityProvider = FutureProvider.autoDispose
    .family<ReaderItemActivity, ({String itemId, int days})>((
      ref,
      params,
    ) async {
      ref.watch(sessionEpochProvider);
      final api = ref.watch(readerApiProvider);
      try {
        return await api.getItemActivity(params.itemId, days: params.days);
      } on Object {
        return ReaderItemActivity.empty(params.itemId);
      }
    });

/// 个人阅读目标控制器（每日分钟 / 每周分钟 / 年度完本数）。
final readerReadingGoalsProvider =
    AsyncNotifierProvider<ReaderReadingGoalsController, ReaderReadingGoal>(
      ReaderReadingGoalsController.new,
    );

class ReaderReadingGoalsController extends AsyncNotifier<ReaderReadingGoal> {
  @override
  Future<ReaderReadingGoal> build() async {
    ref.watch(sessionEpochProvider);
    final api = ref.watch(readerApiProvider);
    try {
      await ReaderSyncQueue.flush(api: api);
      return await api.getReadingGoals();
    } on Object {
      return const ReaderReadingGoal();
    }
  }

  Future<ReaderReadingGoal> updateGoals({
    required int dailyMinutesTarget,
    required int weeklyMinutesTarget,
    required int yearlyBooksTarget,
  }) async {
    final updated = await ref
        .read(readerApiProvider)
        .updateReadingGoals(
          dailyMinutesTarget: dailyMinutesTarget,
          weeklyMinutesTarget: weeklyMinutesTarget,
          yearlyBooksTarget: yearlyBooksTarget,
        );
    if (ref.mounted) {
      state = AsyncData(updated);
    }
    return updated;
  }
}

/// 年度 365 天阅读热力图 Provider（按年份缓存）。
final readerHeatmapProvider = FutureProvider.autoDispose
    .family<ReaderHeatmap, int>((ref, year) async {
      ref.watch(sessionEpochProvider);
      final api = ref.watch(readerApiProvider);
      try {
        await ReaderSyncQueue.flush(api: api);
        return await api.getReadingHeatmap(year: year);
      } on Object {
        return ReaderHeatmap.empty(year);
      }
    });

/// 书库系列列表 Provider。
final readerSeriesListProvider = FutureProvider.autoDispose
    .family<ReaderSeriesPage, String>((ref, query) async {
      ref.watch(sessionEpochProvider);
      return ref.watch(readerApiProvider).listSeries(query: query);
    });

/// 统一系列详情 Provider（支持 Base64URL seriesKey 或原始系列名）。
final readerSeriesDetailProvider = FutureProvider.autoDispose
    .family<ReaderSeriesDetail, String>((ref, seriesKey) async {
      ref.watch(sessionEpochProvider);
      return ref.watch(readerApiProvider).getSeriesDetail(seriesKey: seriesKey);
    });
