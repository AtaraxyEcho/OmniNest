import 'dart:js_interop';

@JS('navigator.hardwareConcurrency')
external JSNumber? get _hardwareConcurrency;

@JS('navigator.deviceMemory')
external JSNumber? get _deviceMemory;

/// Web 端低性能自动识别（对齐原型 `deviceMemory <= 4 || hardwareConcurrency <= 4`）。
bool detectAutoLowPerf() {
  try {
    final memory = _deviceMemory?.toDartDouble;
    if (memory != null && memory <= 4) {
      return true;
    }
    final cores = _hardwareConcurrency?.toDartInt;
    if (cores != null && cores <= 4) {
      return true;
    }
  } catch (_) {
    // 浏览器隐私策略禁止读取硬件信息时不强行降级。
  }
  return false;
}
