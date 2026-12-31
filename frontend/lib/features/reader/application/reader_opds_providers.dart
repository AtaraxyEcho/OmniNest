import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';

/// OPDS 状态与个人独立应用令牌列表控制器。
final readerOpdsOverviewProvider =
    AsyncNotifierProvider<ReaderOpdsOverviewController, ReaderOpdsOverview>(
      ReaderOpdsOverviewController.new,
    );

class ReaderOpdsOverviewController extends AsyncNotifier<ReaderOpdsOverview> {
  @override
  Future<ReaderOpdsOverview> build() async {
    ref.watch(sessionEpochProvider);
    final api = ref.watch(readerApiProvider);
    try {
      return await api.getOpdsOverview();
    } on Object {
      return const ReaderOpdsOverview();
    }
  }

  Future<ReaderCreatedOpdsToken> createToken({
    required String label,
    int? expiresInDays,
  }) async {
    final created = await ref
        .read(readerApiProvider)
        .createOpdsToken(label: label, expiresInDays: expiresInDays);
    if (ref.mounted) {
      ref.invalidateSelf();
    }
    return created;
  }

  Future<void> revokeToken(String tokenId) async {
    await ref.read(readerApiProvider).revokeOpdsToken(tokenId);
    if (ref.mounted) {
      ref.invalidateSelf();
    }
  }
}

/// 语义重复书扫描与合并治理 Provider。
final readerDuplicatesProvider =
    AsyncNotifierProvider<ReaderDuplicatesController, List<ReaderDuplicateGroup>>(
      ReaderDuplicatesController.new,
    );

class ReaderDuplicatesController
    extends AsyncNotifier<List<ReaderDuplicateGroup>> {
  @override
  Future<List<ReaderDuplicateGroup>> build() async {
    ref.watch(sessionEpochProvider);
    final api = ref.watch(readerApiProvider);
    try {
      return await api.scanDuplicates();
    } on Object {
      return const <ReaderDuplicateGroup>[];
    }
  }

  Future<ReaderDuplicateMergeResult> merge({
    required String keepItemId,
    required List<String> removeItemIds,
    bool migrateAnnotationsAndBookmarks = true,
    bool deleteSourceFiles = false,
  }) async {
    final result = await ref
        .read(readerApiProvider)
        .mergeDuplicates(
          keepItemId: keepItemId,
          removeItemIds: removeItemIds,
          migrateAnnotationsAndBookmarks: migrateAnnotationsAndBookmarks,
          deleteSourceFiles: deleteSourceFiles,
        );
    if (ref.mounted) {
      ref.invalidateSelf();
      ref.invalidate(readerCenterControllerProvider);
    }
    return result;
  }
}
