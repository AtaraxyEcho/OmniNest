part of 'desktop_dialogs.dart';

/// 当前桌面弹层的「关闭并返回值」入口。
///
/// 弹层挂在壳层最外层的全窗口 Overlay，而不是 Navigator 的 route；卡片里
/// 没有 Navigator 祖先，所以调用点统一用 [closeDesktopModal] 收口，不能用
/// `Navigator.pop`。弹层外部（例如直接把 DesktopDialog 摆在页面里）则回退到
/// Navigator，保持既有调用方式可用。
class DesktopModalResultScope extends InheritedWidget {
  const DesktopModalResultScope({
    required this.complete,
    required super.child,
    super.key,
  });

  final void Function([Object? value]) complete;

  static DesktopModalResultScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DesktopModalResultScope>();

  @override
  bool updateShouldNotify(DesktopModalResultScope oldWidget) => false;
}

/// 关闭当前桌面弹层并回传值；不在弹层内时退回 Navigator。
void closeDesktopModal(BuildContext context, [Object? value]) {
  final scope = DesktopModalResultScope.maybeOf(context);
  if (scope != null) {
    scope.complete(value);
    return;
  }
  final navigator = Navigator.of(context);
  if (navigator.canPop()) {
    navigator.pop(value);
    return;
  }
  unawaited(navigator.maybePop(value));
}

/// 标记桌面弹层专用的内部 `Overlay` 作用域，使弹窗/抽屉始终位于单例 `DesktopToasts` 之下。
class DesktopModalOverlayScope extends StatelessWidget {
  const DesktopModalOverlayScope({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final overlay = Overlay.maybeOf(context, rootOverlay: false);
    return _DesktopModalOverlayInherited(overlay: overlay, child: child);
  }
}

class _DesktopModalOverlayInherited extends InheritedWidget {
  const _DesktopModalOverlayInherited({
    required this.overlay,
    required super.child,
  });

  final OverlayState? overlay;

  static OverlayState? maybeOverlayOf(BuildContext context) {
    return context
        .getInheritedWidgetOfExactType<_DesktopModalOverlayInherited>()
        ?.overlay;
  }

  @override
  bool updateShouldNotify(_DesktopModalOverlayInherited oldWidget) =>
      oldWidget.overlay != overlay;
}
