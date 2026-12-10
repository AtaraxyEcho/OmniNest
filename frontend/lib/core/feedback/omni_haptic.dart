import 'dart:async';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 移动端统一触觉反馈服务（对齐原型 `src/mobile/haptic.ts`）。
///
/// 仅用于高价值交互节点：收藏、开关、播放/暂停、长按多选与删除确认。
abstract final class OmniHaptic {
  static const _prefsKey = 'omninest_haptics_enabled';
  static bool _enabled = true;
  static bool _hydrated = false;

  static bool get enabled => _enabled;

  /// 从本机存储恢复触觉反馈开关状态。
  static Future<bool> hydrate() async {
    if (_hydrated) {
      return _enabled;
    }
    final prefs = await SharedPreferences.getInstance();
    _enabled = prefs.getBool(_prefsKey) ?? true;
    _hydrated = true;
    return _enabled;
  }

  /// 更新并持久化触觉反馈开关。
  static Future<void> setEnabled(bool value) async {
    _enabled = value;
    _hydrated = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsKey, value);
  }

  static void tap() {
    if (!_enabled) return;
    unawaited(HapticFeedback.lightImpact());
  }

  static void select() {
    if (!_enabled) return;
    unawaited(HapticFeedback.selectionClick());
  }

  static void success() {
    if (!_enabled) return;
    unawaited(HapticFeedback.mediumImpact());
  }

  static void warn() {
    if (!_enabled) return;
    unawaited(HapticFeedback.heavyImpact());
  }
}
