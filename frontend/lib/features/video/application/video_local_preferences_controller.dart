import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/features/video/data/video_local_preference_store.dart';

final videoLocalPreferenceStoreProvider = Provider<VideoLocalPreferenceStore>(
  (ref) => const VideoLocalPreferenceStore(),
);

final videoLocalPreferencesControllerProvider =
    AsyncNotifierProvider<VideoLocalPreferencesController, bool>(
      VideoLocalPreferencesController.new,
    );

/// 管理影视播放器的设备级提示状态。
class VideoLocalPreferencesController extends AsyncNotifier<bool> {
  @override
  Future<bool> build() {
    return ref
        .read(videoLocalPreferenceStoreProvider)
        .loadAudioCacheNoticeShown();
  }

  Future<void> markAudioCacheNoticeShown() async {
    state = const AsyncData(true);
    await ref
        .read(videoLocalPreferenceStoreProvider)
        .markAudioCacheNoticeShown();
  }
}

final videoSubtitleScaleProvider =
    AsyncNotifierProvider<VideoSubtitleScaleController, double>(
      VideoSubtitleScaleController.new,
    );

/// 持久化播放器的字幕字号缩放倍率，跨视频会话保持一致。
class VideoSubtitleScaleController extends AsyncNotifier<double> {
  @override
  Future<double> build() {
    return ref.read(videoLocalPreferenceStoreProvider).loadSubtitleScale();
  }

  Future<void> setScale(double scale) async {
    final clamped = scale.clamp(0.7, 1.6);
    state = AsyncData(clamped);
    await ref
        .read(videoLocalPreferenceStoreProvider)
        .saveSubtitleScale(clamped);
  }
}
