import 'package:shared_preferences/shared_preferences.dart';

/// 播放器跨会话保留的本地设备偏好（音量、静音、倍速、字幕外观与自动连播）。
class VideoPlaybackPreferences {
  const VideoPlaybackPreferences({
    this.volume = 100.0,
    this.muted = false,
    this.playbackSpeed = 1.0,
    this.subtitleColor = 'white',
    this.subtitleBgOpacity = 0.6,
    this.autoplayNextEpisode = true,
  });

  final double volume;
  final bool muted;
  final double playbackSpeed;

  /// 字幕前景色档位：`'white'` 或 `'yellow'`。
  final String subtitleColor;

  /// 字幕底色不透明度：0.0（无底色）~ 0.9（深底）。
  final double subtitleBgOpacity;

  /// 剧集单集播完后是否倒计时自动连播下一集。
  final bool autoplayNextEpisode;

  VideoPlaybackPreferences copyWith({
    double? volume,
    bool? muted,
    double? playbackSpeed,
    String? subtitleColor,
    double? subtitleBgOpacity,
    bool? autoplayNextEpisode,
  }) {
    return VideoPlaybackPreferences(
      volume: volume ?? this.volume,
      muted: muted ?? this.muted,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
      subtitleColor: subtitleColor ?? this.subtitleColor,
      subtitleBgOpacity: subtitleBgOpacity ?? this.subtitleBgOpacity,
      autoplayNextEpisode: autoplayNextEpisode ?? this.autoplayNextEpisode,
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
  static const _subtitleColorKey = 'video_subtitle_color';
  static const _subtitleBgOpacityKey = 'video_subtitle_bg_opacity';
  static const _autoplayNextKey = 'video_player_autoplay_next';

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
    final rawColor = preferences.getString(_subtitleColorKey);
    final subtitleColor = rawColor == 'yellow' ? 'yellow' : 'white';
    final rawBgOpacity = preferences.getDouble(_subtitleBgOpacityKey);
    final subtitleBgOpacity =
        rawBgOpacity == null || !rawBgOpacity.isFinite
            ? 0.6
            : rawBgOpacity.clamp(0.0, 0.9).toDouble();
    final autoplayNext = preferences.getBool(_autoplayNextKey) ?? true;
    return VideoPlaybackPreferences(
      volume: volume,
      muted: muted,
      playbackSpeed: speed,
      subtitleColor: subtitleColor,
      subtitleBgOpacity: subtitleBgOpacity,
      autoplayNextEpisode: autoplayNext,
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

  Future<void> saveSubtitleColor(String color) async {
    final normalized = color == 'yellow' ? 'yellow' : 'white';
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_subtitleColorKey, normalized);
  }

  Future<void> saveSubtitleBgOpacity(double opacity) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setDouble(_subtitleBgOpacityKey, opacity.clamp(0.0, 0.9));
  }

  Future<void> saveAutoplayNextEpisode(bool enabled) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_autoplayNextKey, enabled);
  }
}
