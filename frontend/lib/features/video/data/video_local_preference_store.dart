import 'package:shared_preferences/shared_preferences.dart';

/// 播放器跨会话保留的本地设备偏好（音量、静音、倍速）。
class VideoPlaybackPreferences {
  const VideoPlaybackPreferences({
    this.volume = 100.0,
    this.muted = false,
    this.playbackSpeed = 1.0,
  });

  final double volume;
  final bool muted;
  final double playbackSpeed;

  VideoPlaybackPreferences copyWith({
    double? volume,
    bool? muted,
    double? playbackSpeed,
  }) {
    return VideoPlaybackPreferences(
      volume: volume ?? this.volume,
      muted: muted ?? this.muted,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
    );
  }
}

/// 保存影视播放器仅与当前设备相关的轻量偏好。
class VideoLocalPreferenceStore {
  const VideoLocalPreferenceStore();

  static const _audioCacheNoticeShownKey = 'audio_cache_notice_shown';
  static const _subtitleScaleKey = 'video_subtitle_scale';
  static const _volumeKey = 'video_player_volume';
  static const _mutedKey = 'video_player_muted';
  static const _playbackSpeedKey = 'video_player_speed';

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

  Future<VideoPlaybackPreferences> loadPlaybackPreferences() async {
    final preferences = await SharedPreferences.getInstance();
    final rawVolume = preferences.getDouble(_volumeKey);
    final volume =
        rawVolume == null || !rawVolume.isFinite
            ? 100.0
            : rawVolume.clamp(0.0, 100.0).toDouble();
    final muted = preferences.getBool(_mutedKey) ?? false;
    final rawSpeed = preferences.getDouble(_playbackSpeedKey);
    final speed =
        rawSpeed == null || !rawSpeed.isFinite
            ? 1.0
            : rawSpeed.clamp(0.5, 2.0).toDouble();
    return VideoPlaybackPreferences(
      volume: volume,
      muted: muted,
      playbackSpeed: speed,
    );
  }

  Future<void> saveVolume(double volume) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setDouble(_volumeKey, volume.clamp(0.0, 100.0));
  }

  Future<void> saveMuted(bool muted) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_mutedKey, muted);
  }

  Future<void> savePlaybackSpeed(double speed) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setDouble(_playbackSpeedKey, speed.clamp(0.5, 2.0));
  }
}
