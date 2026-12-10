import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';

/// 移动端触觉反馈开关控制器。
class HapticsController extends Notifier<bool> {
  @override
  bool build() {
    _hydrate();
    return OmniHaptic.enabled;
  }

  Future<void> _hydrate() async {
    final value = await OmniHaptic.hydrate();
    if (!ref.mounted) {
      return;
    }
    if (state != value) {
      state = value;
    }
  }

  Future<void> setEnabled(bool value) async {
    state = value;
    await OmniHaptic.setEnabled(value);
  }
}

final hapticsEnabledProvider = NotifierProvider<HapticsController, bool>(
  HapticsController.new,
);
