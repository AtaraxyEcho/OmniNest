import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'low_perf_probe_stub.dart'
    if (dart.library.js_interop) 'low_perf_probe_web.dart'
    if (dart.library.io) 'low_perf_probe_io.dart';

/// 低性能视觉降级策略。
enum LowPerfMode { auto, on, off }

const _lowPerfPrefsKey = 'omninest_low_perf_mode';

/// 移动端低性能降级状态控制器（持久化至本机 SharedPreferences）。
class LowPerfController extends Notifier<LowPerfMode> {
  @override
  LowPerfMode build() {
    _hydrate();
    return LowPerfMode.auto;
  }

  Future<void> _hydrate() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_lowPerfPrefsKey);
    final parsed = switch (raw) {
      'on' => LowPerfMode.on,
      'off' => LowPerfMode.off,
      _ => LowPerfMode.auto,
    };
    if (!ref.mounted) {
      return;
    }
    if (state != parsed) {
      state = parsed;
    }
  }

  Future<void> setMode(LowPerfMode mode) async {
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lowPerfPrefsKey, mode.name);
  }

  Future<void> setEnabled(bool enabled) {
    return setMode(enabled ? LowPerfMode.on : LowPerfMode.off);
  }
}

final lowPerfModeProvider = NotifierProvider<LowPerfController, LowPerfMode>(
  LowPerfController.new,
);

/// 当前是否实际处于低性能降级状态。
final isLowPerfEnabledProvider = Provider<bool>((ref) {
  final mode = ref.watch(lowPerfModeProvider);
  return switch (mode) {
    LowPerfMode.on => true,
    LowPerfMode.off => false,
    LowPerfMode.auto => detectAutoLowPerf(),
  };
});
