import 'dart:async';

/// Web/移动端的窗口管理器初始化空实现。
Future<void> ensureDesktopWindowManagerInitialized() async {}

/// Web/移动端的桌面壳层引导空实现。
Future<void> bootstrapDesktopShell({
  List<String> arguments = const <String>[],
}) async {}

/// Web/移动端的延迟壳层初始化取消空实现。
void cancelDeferredDesktopShellInit() {}
