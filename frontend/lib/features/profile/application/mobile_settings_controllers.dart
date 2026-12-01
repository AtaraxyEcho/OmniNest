import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:omninest/core/utils/download_url_policy.dart';
import 'package:omninest/features/files/domain/file_repository.dart';
import 'package:omninest/features/files/file_dashboard.dart';
import 'package:omninest/features/portal/application/weather_provider.dart';
import 'package:omninest/features/portal/portal_ui.dart';

/// 移动设置只通过本层访问文件、天气与更新能力，展示层不持有 API 对象。
final mobileDuplicateScanProvider = Provider<MobileDuplicateScan>((ref) {
  return MobileDuplicateScan(ref.watch(fileRepositoryProvider));
});

class MobileDuplicateScan {
  const MobileDuplicateScan(this._repository);

  final FileRepository _repository;

  Future<FileDuplicateSummary> scan() => _repository.scanDuplicates();

  Future<FileDuplicateGroupPage> listGroups({int page = 0, int size = 20}) {
    final repo = _repository;
    if (repo case final FileDuplicateCleanupRepository cleanup) {
      return cleanup.listDuplicateGroups(page: page, size: size);
    }
    return Future<FileDuplicateGroupPage>.value(
      const FileDuplicateGroupPage(
        items: <FileDuplicateGroup>[],
        page: 0,
        size: 20,
        totalElements: 0,
        totalPages: 0,
      ),
    );
  }

  Future<List<FileDuplicateTrashItemResult>> trashDuplicates(
    List<String> fileIds,
  ) {
    final repo = _repository;
    if (repo case final FileDuplicateCleanupRepository cleanup) {
      return cleanup.trashDuplicateFiles(fileIds);
    }
    return Future<List<FileDuplicateTrashItemResult>>.value(
      const <FileDuplicateTrashItemResult>[],
    );
  }
}

final mobileWeatherSearchProvider = AsyncNotifierProvider<
  MobileWeatherSearchController,
  List<WeatherCitySuggestion>
>(MobileWeatherSearchController.new);

/// 防抖与请求代数防止旧城市建议覆盖新输入；取消令牌同时释放地理编码连接。
class MobileWeatherSearchController
    extends AsyncNotifier<List<WeatherCitySuggestion>> {
  Timer? _timer;
  CancelToken? _token;
  int _generation = 0;

  @override
  Future<List<WeatherCitySuggestion>> build() async {
    ref.onDispose(() {
      _timer?.cancel();
      _token?.cancel();
      _generation++;
    });
    return const [];
  }

  /// 取消在途搜索并清空候选项（选定城市或失焦收起面板时使用）。
  void clear() {
    _timer?.cancel();
    _token?.cancel();
    _generation++;
    state = const AsyncData([]);
  }

  void search(String query, String language) {
    _timer?.cancel();
    _token?.cancel();
    final generation = ++_generation;
    final normalized = query.trim();
    if (normalized.length < 2) {
      state = const AsyncData([]);
      return;
    }
    state = const AsyncLoading();
    _timer = Timer(const Duration(milliseconds: 350), () {
      unawaited(_load(normalized, language, generation));
    });
  }

  Future<void> _load(String query, String language, int generation) async {
    final token = CancelToken();
    _token = token;
    try {
      final result = await ref
          .read(weatherApiProvider)
          .searchCities(query, language: language, cancelToken: token);
      if (!ref.mounted || generation != _generation) return;
      state = AsyncData(result);
    } on Object catch (error) {
      if (!ref.mounted ||
          generation != _generation ||
          (error is DioException && CancelToken.isCancel(error))) {
        return;
      }
      state = AsyncError(
        StateError('weather-city-search-failed'),
        StackTrace.current,
      );
    }
  }
}

final profileAppVersionProvider = FutureProvider<String?>((ref) async {
  try {
    final info = await PackageInfo.fromPlatform();
    final build = info.buildNumber.trim();
    return build.isEmpty ? info.version : '${info.version} ($build)';
  } on Object {
    return null;
  }
});

final profileUpdateLinkProvider = Provider<ProfileUpdateLink>((ref) {
  return const ProfileUpdateLink();
});

class ProfileUpdateLink {
  const ProfileUpdateLink();

  Future<bool> open(String rawUrl) async {
    if (!isSafeDownloadTarget(rawUrl.trim())) return false;
    return launchUrl(
      Uri.parse(rawUrl.trim()),
      mode: LaunchMode.externalApplication,
    );
  }
}
