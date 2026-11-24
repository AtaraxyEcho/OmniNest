import 'package:shared_preferences/shared_preferences.dart';

/// 保存影视播放器仅与当前设备相关的轻量偏好。
class VideoLocalPreferenceStore {
  const VideoLocalPreferenceStore();

  static const _audioCacheNoticeShownKey = 'audio_cache_notice_shown';
  static const _subtitleScaleKey = 'video_subtitle_scale';

  Future<bool> loadAudioCacheNoticeShown() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(_audioCacheNoticeShownKey) ?? false;
  }

  Future<void> markAudioCacheNoticeShown() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_audioCacheNoticeShownKey, true);
  }

  Future<double> loadSubtitleScale() async {
    final preferences = await SharedPreferences.getInstance();
    final value = preferences.getDouble(_subtitleScaleKey);
    if (value == null || !value.isFinite) {
      return 1.0;
    }
    return value.clamp(0.7, 1.6);
  }

  Future<void> saveSubtitleScale(double scale) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setDouble(_subtitleScaleKey, scale.clamp(0.7, 1.6));
  }
}
