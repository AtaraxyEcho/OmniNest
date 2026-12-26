import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 启动门控总预算：任何门控 provider 悬挂都不允许让 /boot 无限等待。
///
/// 须高于初始化探测（6s）与 Android KeyStore 冷启动首次解包，避免合法已登录设备
/// 在刷新令牌尚在途时被过早踢回登录页。
const Duration bootGateBudget = Duration(seconds: 8);

/// 单独成 Provider 便于测试注入短预算，不必真的等五秒。
final bootGateBudgetProvider = Provider<Duration>((ref) => bootGateBudget);

final bootGateElapsedProvider = NotifierProvider<BootGate, bool>(BootGate.new);

class BootGate extends Notifier<bool> {
  Timer? _timer;

  @override
  bool build() {
    _timer = Timer(ref.watch(bootGateBudgetProvider), () {
      state = true;
    });
    ref.onDispose(() => _timer?.cancel());
    return false;
  }
}

/// 创建路由刷新源并接上看门狗：到期自增一次，强制重算 redirect。
ValueNotifier<int> installBootGate(Ref ref) {
  final refreshListenable = ValueNotifier<int>(0);
  ref.listen(bootGateElapsedProvider, (previous, next) {
    if (next) {
      refreshListenable.value++;
    }
  });
  return refreshListenable;
}

/// 到期前的 loading 如实上报；到期后一律按「检查已结束」放行。
bool bootGateAllowsWaiting(Ref ref) => !ref.read(bootGateElapsedProvider);
