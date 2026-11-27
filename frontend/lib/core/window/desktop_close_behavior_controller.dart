import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/core/window/desktop_close_action.dart';
import 'package:omninest/core/window/desktop_close_flow.dart';

/// 桌面端关闭窗口行为偏好（设备级）；null 表示每次关闭时询问。
final desktopCloseBehaviorProvider =
    AsyncNotifierProvider<DesktopCloseBehaviorController, DesktopCloseAction?>(
      DesktopCloseBehaviorController.new,
    );

class DesktopCloseBehaviorController
    extends AsyncNotifier<DesktopCloseAction?> {
  @override
  Future<DesktopCloseAction?> build() {
    final changes = DesktopCloseFlow.instance.rememberedChanges;
    void onRememberedChanged() {
      if (!ref.mounted) {
        return;
      }
      state = AsyncData(changes.value.action);
    }

    changes.addListener(onRememberedChanged);
    ref.onDispose(() => changes.removeListener(onRememberedChanged));
    return DesktopCloseFlow.instance.readRememberedAction();
  }

  Future<void> setAction(DesktopCloseAction? action) async {
    state = AsyncData(action);
    await DesktopCloseFlow.instance.rememberAction(action);
  }
}
