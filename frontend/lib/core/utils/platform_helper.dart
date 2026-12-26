import 'package:flutter/foundation.dart';

/// 当前是否运行在 Web 平台。
bool get isWebPlatform => kIsWeb;

/// 当前是否运行在移动平台（Android / iOS）。
bool get isMobilePlatform =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// 当前是否运行在原生移动端或触控移动浏览器（Android / iOS，含 iPad / Android 平板 Web）。
///
/// 认证/引导页使用此判据与路由层的平板外壳分支保持一致，避免 1200px+ 触控平板 Web
/// 落入桌面登录/引导布局。
bool get isMobileOrTouchWeb =>
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS;

/// 当前是否运行在桌面平台（Windows / Linux / macOS）。
bool get isDesktopPlatform =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS);

/// 桌面浏览器与原生桌面使用统一背景默认值，移动浏览器与原生移动端保持冻结。
bool get usesDesktopBackdropDefaults =>
    defaultTargetPlatform == TargetPlatform.windows ||
    defaultTargetPlatform == TargetPlatform.linux ||
    defaultTargetPlatform == TargetPlatform.macOS;

/// 当前是否运行在 Android 平台。
bool get isAndroidPlatform =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// 当前是否运行在 iOS 平台。
bool get isIOSPlatform =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

/// 是否支持翻页模式（左右滑动）。
///
/// 懒加载分页按需计算单页。桌面浏览器与原生客户端支持分页；手机浏览器保留
/// 滚动模式，以便触控阅读继续使用窄屏布局。
bool get supportsPageMode =>
    !kIsWeb ||
    (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS);

/// 页内全屏命令的分发目标。
enum FullscreenCommandTarget {
  /// 无可用全屏入口（移动端等）。
  none,

  /// Web Fullscreen API（`fullscreen_helper`）。
  browser,

  /// 桌面窗口 chrome（window_manager / 原生通道）。
  windowChrome,
}

/// 根据平台决定页内全屏命令应走的通道。
///
/// Web 必须走浏览器 Fullscreen API；桌面走 windowChromeController；
/// 移动端不提供全屏切换（见 [PlatformCapabilities.supportsFullscreenToggle]）。
FullscreenCommandTarget resolveFullscreenCommandTarget({
  required bool isWeb,
  required bool isDesktop,
}) {
  if (isWeb) {
    return FullscreenCommandTarget.browser;
  }
  if (isDesktop) {
    return FullscreenCommandTarget.windowChrome;
  }
  return FullscreenCommandTarget.none;
}
