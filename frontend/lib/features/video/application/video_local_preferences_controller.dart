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

final videoPlaybackPreferencesProvider = AsyncNotifierProvider<
  VideoPlaybackPreferencesController,
  VideoPlaybackPreferences
>(VideoPlaybackPreferencesController.new);

/// 持久化播放器的音量、静音与倍速偏好，跨影片会话自动恢复。
class VideoPlaybackPreferencesController
    extends AsyncNotifier<VideoPlaybackPreferences> {
  @override
  Future<VideoPlaybackPreferences> build() {
    return ref
        .read(videoLocalPreferenceStoreProvider)
        .loadPlaybackPreferences();
  }

  Future<void> setVolume(double volume) async {
    final clamped = volume.clamp(0.0, 100.0).toDouble();
    final current = state.asData?.value ?? const VideoPlaybackPreferences();
    state = AsyncData(current.copyWith(volume: clamped));
    await ref.read(videoLocalPreferenceStoreProvider).saveVolume(clamped);
  }

  Future<void> setMuted(bool muted) async {
    final current = state.asData?.value ?? const VideoPlaybackPreferences();
    state = AsyncData(current.copyWith(muted: muted));
    await ref.read(videoLocalPreferenceStoreProvider).saveMuted(muted);
  }

  Future<void> setPlaybackSpeed(double speed) async {
    final clamped = speed.clamp(0.5, 2.0).toDouble();
    final current = state.asData?.value ?? const VideoPlaybackPreferences();
    state = AsyncData(current.copyWith(playbackSpeed: clamped));
    await ref
        .read(videoLocalPreferenceStoreProvider)
        .savePlaybackSpeed(clamped);
  }

  Future<void> setSubtitleColor(String color) async {
    final normalized = color == 'yellow' ? 'yellow' : 'white';
    final current = state.asData?.value ?? const VideoPlaybackPreferences();
    state = AsyncData(current.copyWith(subtitleColor: normalized));
    await ref
        .read(videoLocalPreferenceStoreProvider)
        .saveSubtitleColor(normalized);
  }

  Future<void> setSubtitleBgOpacity(double opacity) async {
    final clamped = opacity.clamp(0.0, 0.9).toDouble();
    final current = state.asData?.value ?? const VideoPlaybackPreferences();
    state = AsyncData(current.copyWith(subtitleBgOpacity: clamped));
    await ref
        .read(videoLocalPreferenceStoreProvider)
        .saveSubtitleBgOpacity(clamped);
  }

  Future<void> setAutoplayNextEpisode(bool enabled) async {
    final current = state.asData?.value ?? const VideoPlaybackPreferences();
    state = AsyncData(current.copyWith(autoplayNextEpisode: enabled));
    await ref
        .read(videoLocalPreferenceStoreProvider)
        .saveAutoplayNextEpisode(enabled);
  }
}
