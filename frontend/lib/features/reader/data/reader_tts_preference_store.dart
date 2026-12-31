import 'package:shared_preferences/shared_preferences.dart';

/// 保存阅读器语音朗读的设备级个人偏好（倍速、首选引擎渠道、各渠道音色覆盖、设备系统音色）。
class ReaderTtsPreferenceStore {
  const ReaderTtsPreferenceStore();

  static const _speedKey = 'tts_speed';
  static const _preferredProviderKey = 'tts_preferred_provider';
  static const _neuralVoiceKeyPrefix = 'tts_neural_voice_';
  static const _systemVoiceNameKey = 'tts_system_voice_name';
  static const _systemVoiceLocaleKey = 'tts_system_voice_locale';
  static const defaultSpeed = 1.0;

  Future<double> loadSpeed() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getDouble(_speedKey) ?? defaultSpeed;
  }

  Future<void> saveSpeed(double speed) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setDouble(_speedKey, speed);
  }

  /// 读取读者首选语音渠道（`sidecar` / `azure` / `openai` / `system`；null 表示跟随管理员默认推荐）。
  Future<String?> loadPreferredProvider() async {
    final preferences = await SharedPreferences.getInstance();
    final value = preferences.getString(_preferredProviderKey)?.trim();
    if (value == null || value.isEmpty) return null;
    return value.toLowerCase();
  }

  Future<void> savePreferredProvider(String? provider) async {
    final preferences = await SharedPreferences.getInstance();
    final trimmed = provider?.trim().toLowerCase() ?? '';
    if (trimmed.isEmpty) {
      await preferences.remove(_preferredProviderKey);
    } else {
      await preferences.setString(_preferredProviderKey, trimmed);
    }
  }

  /// 读取指定渠道下的个人神经音色覆盖（返回 null 表示跟随该渠道默认音色）。
  Future<String?> loadNeuralVoiceOverride(String provider) async {
    if (provider.isEmpty || provider == 'system') return null;
    final preferences = await SharedPreferences.getInstance();
    final value = preferences.getString('$_neuralVoiceKeyPrefix$provider');
    return (value == null || value.trim().isEmpty) ? null : value.trim();
  }

  Future<void> saveNeuralVoiceOverride(String provider, String? voiceId) async {
    if (provider.isEmpty || provider == 'system') return;
    final preferences = await SharedPreferences.getInstance();
    final key = '$_neuralVoiceKeyPrefix$provider';
    final trimmed = voiceId?.trim() ?? '';
    if (trimmed.isEmpty) {
      await preferences.remove(key);
    } else {
      await preferences.setString(key, trimmed);
    }
  }

  /// 读取设备本机系统 TTS 个人偏好音色（name, locale）。
  Future<(String, String)?> loadSystemVoice() async {
    final preferences = await SharedPreferences.getInstance();
    final name = preferences.getString(_systemVoiceNameKey)?.trim() ?? '';
    final locale = preferences.getString(_systemVoiceLocaleKey)?.trim() ?? '';
    if (name.isEmpty) return null;
    return (name, locale);
  }

  Future<void> saveSystemVoice({String? name, String? locale}) async {
    final preferences = await SharedPreferences.getInstance();
    final trimmedName = name?.trim() ?? '';
    if (trimmedName.isEmpty) {
      await preferences.remove(_systemVoiceNameKey);
      await preferences.remove(_systemVoiceLocaleKey);
    } else {
      await preferences.setString(_systemVoiceNameKey, trimmedName);
      await preferences.setString(_systemVoiceLocaleKey, locale?.trim() ?? '');
    }
  }
}
