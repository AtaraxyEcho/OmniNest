import 'dart:io';

/// 原生端低性能自动识别：核心数 <= 4 且非自动化测试环境时默认降级。
bool detectAutoLowPerf() {
  if (Platform.environment.containsKey('FLUTTER_TEST')) {
    return false;
  }
  return Platform.numberOfProcessors <= 4;
}
