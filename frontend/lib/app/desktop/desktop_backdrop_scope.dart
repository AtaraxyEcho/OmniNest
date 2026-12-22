import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 壁纸的作用范围（样例 `Settings.tsx` 的 "Apply to"）。
///
/// 这是**设备级**偏好：样例把它存在浏览器本地，不同设备本来就可以不同
/// （同一页还有 "Choose per device"）。因此不进服务端 `AppBackdropSettings`，
/// 避免把「这台机器想让壁纸铺到哪」同步给别的设备。
enum DesktopBackdropScope {
  /// 全站：所有工作区页面都铺壁纸。
  everywhere,

  /// 首页与音乐：其余页面保持纯色环境底，读长文/看片时更干净。
  homeMusic,

  /// 仅首页：只在门户首页展示壁纸，媒体库/音乐/阅读/文件均退回纯色环境底。
  homeOnly,
}

/// 桌面壁纸上的文字极性（样例 `BackdropView.tsx:100` 的 "Text on wallpaper"）。
enum DesktopBackdropInk {
  /// 自动按壁纸明暗采样切换。
  auto,

  /// 强制浅色文字（适配暗色壁纸，Dim 层同步压暗）。
  light,

  /// 强制深色文字（适配亮色壁纸，Dim 层同步提亮）。
  dark,
}

const _scopeKey = 'desktop.backdrop.scope';
const _inkKey = 'desktop.backdrop.ink';

final desktopBackdropScopeProvider =
    NotifierProvider<DesktopBackdropScopeController, DesktopBackdropScope>(
      DesktopBackdropScopeController.new,
    );

final desktopBackdropInkProvider =
    NotifierProvider<DesktopBackdropInkController, DesktopBackdropInk>(
      DesktopBackdropInkController.new,
    );

class DesktopBackdropInkController extends Notifier<DesktopBackdropInk> {
  bool _disposed = false;
  bool _userSelected = false;

  @override
  DesktopBackdropInk build() {
    _disposed = false;
    _userSelected = false;
    ref.onDispose(() => _disposed = true);
    unawaited(_restore());
    return DesktopBackdropInk.auto;
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_disposed || _userSelected) {
        return;
      }
      final saved = prefs.getString(_inkKey);
      if (saved == DesktopBackdropInk.light.name) {
        state = DesktopBackdropInk.light;
      } else if (saved == DesktopBackdropInk.dark.name) {
        state = DesktopBackdropInk.dark;
      } else if (saved == DesktopBackdropInk.auto.name) {
        state = DesktopBackdropInk.auto;
      }
    } on Object {
      // 测试环境或偏好插件未就绪时保持默认自动极性。
    }
  }

  Future<void> select(DesktopBackdropInk ink) async {
    _userSelected = true;
    if (state == ink) {
      return;
    }
    state = ink;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_inkKey, ink.name);
    } on Object {
      // 写失败不影响当前会话生效。
    }
  }
}

class DesktopBackdropScopeController extends Notifier<DesktopBackdropScope> {
  bool _disposed = false;
  bool _userSelected = false;

  @override
  DesktopBackdropScope build() {
    _disposed = false;
    _userSelected = false;
    ref.onDispose(() => _disposed = true);
    unawaited(_restore());
    return DesktopBackdropScope.homeMusic;
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_disposed || _userSelected) {
        return;
      }
      final saved = prefs.getString(_scopeKey);
      if (saved == DesktopBackdropScope.everywhere.name) {
        state = DesktopBackdropScope.everywhere;
      } else if (saved == DesktopBackdropScope.homeMusic.name) {
        state = DesktopBackdropScope.homeMusic;
      } else if (saved == DesktopBackdropScope.homeOnly.name) {
        state = DesktopBackdropScope.homeOnly;
      }
    } on Object {
      // 偏好后端不可用（比如测试环境还没注册插件）时保持默认值，
      // 壁纸范围不是关键路径，不值得把整个设置页拖崩。
    }
  }

  Future<void> select(DesktopBackdropScope scope) async {
    _userSelected = true;
    if (state == scope) {
      return;
    }
    state = scope;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_scopeKey, scope.name);
    } on Object {
      // 同上：写失败只影响下次启动的默认值。
    }
  }
}
