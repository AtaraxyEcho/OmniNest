import 'dart:io';

/// 原生端低性能自动识别：仅极旧双核及以下设备且非自动化测试环境时默认降级，
/// 避免四核平板与标准模拟器在玻璃模式下被误判降级而全局失去毛玻璃模糊。
bool detectAutoLowPerf() {
  if (Platform.environment.containsKey('FLUTTER_TEST')) {
    return false;
  }
  return Platform.numberOfProcessors <= 2;
}
