import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_shell.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/desktop_workspace_keep_alive.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';

/// 判断当前主焦点是否位于文本输入框内（覆盖节点自身与祖先 EditableText）。
bool isDesktopTextInputFocused() {
  final focusedContext = FocusManager.instance.primaryFocus?.context;
  if (focusedContext == null) {
    return false;
  }
  return focusedContext.widget is EditableText ||
      focusedContext.findAncestorWidgetOfExactType<EditableText>() != null;
}

/// 判断是否按下了控制类修饰键（Ctrl / Meta / Alt）。
bool hasDesktopControlModifier() {
  final keyboard = HardwareKeyboard.instance;
  return keyboard.isControlPressed ||
      keyboard.isMetaPressed ||
      keyboard.isAltPressed;
}

/// 判断底层工作区页面（如相册网格、地球视图）当前是否处于可响应键盘快捷键的前台态。
///
/// 桌面端采用双 Navigator 架构：全屏看图器/播放器/阅读器推入根 Navigator 时，
/// 底层工作区页面在其局部 Navigator 内 `ModalRoute.isCurrent` 仍为 true。
/// 因此必须同时核验：无输入框焦点、无桌面弹窗、无命令面板/快捷键表/顶栏面板打开、
/// 且根路由仍处于 `DesktopShellMode.chrome`。
bool isDesktopWorkspaceKeyboardReady(BuildContext context) {
  if (!DesktopWorkspaceActiveScope.isActive(context)) {
    return false;
  }
  if (isDesktopTextInputFocused() || hasOpenDesktopModal) {
    return false;
  }
  final modalRoute = ModalRoute.of(context);
  if (modalRoute != null && !modalRoute.isCurrent) {
    return false;
  }
  try {
    final container = ProviderScope.containerOf(context, listen: false);
    final shellState = container.read(desktopShellProvider);
    if (shellState.commandPaletteOpen ||
        shellState.shortcutsOpen ||
        shellState.panel != DesktopPanel.none) {
      return false;
    }
  } on Object {
    // 独立组件单测可能未挂载 ProviderScope，继续执行路由态判定即可。
  }
  final router =
      context.getInheritedWidgetOfExactType<DesktopRouterScope>()?.router ??
      GoRouter.maybeOf(context);
  if (router != null) {
    final mode = desktopShellModeForPath(desktopActiveRoutePath(router));
    if (mode != DesktopShellMode.chrome) {
      return false;
    }
  }
  return true;
}

/// 判断全屏沉浸页（看图器、正在播放等）当前是否可直接响应全局硬件键盘事件。
///
/// 沉浸页在双 Navigator 切换时，外层 `FocusScope` 常仍保留旧焦点导致
/// `Focus(autofocus: true)` 收不到按键；挂到 `HardwareKeyboard` 并经此守卫
/// 排除输入框、修饰键、桌面弹层与非当前路由后，可稳定响应 Esc 与方向键。
bool isDesktopImmersiveKeyboardReady(BuildContext context) {
  if (isDesktopTextInputFocused() ||
      hasDesktopControlModifier() ||
      hasOpenDesktopModal) {
    return false;
  }
  final modalRoute = ModalRoute.of(context);
  return modalRoute == null || modalRoute.isCurrent;
}
