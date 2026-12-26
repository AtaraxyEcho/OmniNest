import 'package:flutter_riverpod/flutter_riverpod.dart';

const appearanceDeviceModeKey = 'appearance.device.theme_mode';
const appearanceDeviceFontScaleKey = 'appearance.device.font_scale';
const localeDeviceLanguageKey = 'locale.device.language';
const legacyGlobalThemeModeKey = 'global_theme_mode';
const legacyGlobalLanguageKey = 'global_language';

/// 非敏感服务器地址镜像键：在冷启动阶段随 SharedPreferences 一次预读，
/// 彻底规避 Android KeyStore / 桌面凭据库首次异步解包慢导致的「假未配置」。
const serverConfigMirrorPrefsKey = 'omninest.server_config.mirror.v1';

/// 客户端稳定设备标识键：用于向后端上报 X-Device-Id（新设备登录通知与会话列表识别）。
const authDeviceIdPrefsKey = 'omninest.auth.device_id.v1';

class AppBootstrapData {
  const AppBootstrapData({
    this.themeModeName = 'dark',
    this.languageCode = 'zh',
    this.fontScaleName = 'followSystem',
    this.serverConfigMirrorJson,
    this.deviceId,
  });

  final String themeModeName;
  final String languageCode;

  /// 设备本地字体档位名，冷启动预读避免首帧以默认档位渲染后跳变。
  final String fontScaleName;

  /// 服务器地址 JSON 镜像；冷启动 0ms 就绪，无须等待安全存储初始化。
  final String? serverConfigMirrorJson;

  /// 持久化稳定设备标识（UUID v4）。
  final String? deviceId;
}

final appBootstrapDataProvider = Provider<AppBootstrapData>((ref) {
  return const AppBootstrapData();
});
